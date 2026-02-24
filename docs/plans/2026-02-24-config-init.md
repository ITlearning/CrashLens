# Config & Init Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** `crashlens init`으로 API key + default LLM을 최초 1회 설정하면 이후 플래그 없이 `crashlens analyze --crash file.crash`만으로 실행 가능.

**Architecture:** `CrashLensConfig` (Codable) 모델을 `~/.config/crashlens/config.json`에 저장. `AnalyzeCommand.resolveAPIKey` 조회 체인에 config 파일을 추가. `crashlens init`은 인터랙티브 셋업, `crashlens config set/show`는 비인터랙티브 변형.

**Tech Stack:** Swift 6, ArgumentParser, Foundation (FileManager, JSONEncoder/Decoder)

---

## Task 1: CrashLensConfig 모델

**Files:**
- Create: `Sources/CrashLensCore/Config/CrashLensConfig.swift`
- Create: `Tests/CrashLensCoreTests/CrashLensConfigTests.swift`

**Step 1: 실패 테스트 작성**

```swift
// Tests/CrashLensCoreTests/CrashLensConfigTests.swift
import Testing
import Foundation
@testable import CrashLensCore

@Test func configRoundtrip() throws {
    let config = CrashLensConfig(
        defaultLLM: "claude",
        claudeKey: "sk-ant-test",
        geminiKey: nil,
        openaiKey: nil
    )
    let data = try JSONEncoder().encode(config)
    let decoded = try JSONDecoder().decode(CrashLensConfig.self, from: data)
    #expect(decoded.defaultLLM == "claude")
    #expect(decoded.claudeKey == "sk-ant-test")
    #expect(decoded.geminiKey == nil)
}

@Test func configKey() {
    let config = CrashLensConfig(
        defaultLLM: "gemini",
        claudeKey: "sk-ant-test",
        geminiKey: "AIza-test",
        openaiKey: "sk-oai-test"
    )
    #expect(config.key(for: "claude") == "sk-ant-test")
    #expect(config.key(for: "gemini") == "AIza-test")
    #expect(config.key(for: "openai") == "sk-oai-test")
    #expect(config.key(for: "none") == nil)
}

@Test func configLoadSaveRoundtrip() throws {
    let tmp = FileManager.default.temporaryDirectory
        .appendingPathComponent("crashlens-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmp) }

    let fileURL = tmp.appendingPathComponent("config.json")
    let config = CrashLensConfig(defaultLLM: "openai", claudeKey: nil, geminiKey: nil, openaiKey: "sk-oai")
    try config.save(to: fileURL)
    let loaded = try CrashLensConfig.load(from: fileURL)
    #expect(loaded.defaultLLM == "openai")
    #expect(loaded.openaiKey == "sk-oai")
}
```

**Step 2: 테스트 실행 — 실패 확인**

```bash
swift test --filter CrashLensConfigTests 2>&1 | tail -5
```
Expected: 컴파일 에러 (`CrashLensConfig` not found)

**Step 3: 구현**

```swift
// Sources/CrashLensCore/Config/CrashLensConfig.swift
import Foundation

public struct CrashLensConfig: Codable {
    public var defaultLLM: String?
    public var claudeKey: String?
    public var geminiKey: String?
    public var openaiKey: String?

    public init(defaultLLM: String?, claudeKey: String?, geminiKey: String?, openaiKey: String?) {
        self.defaultLLM = defaultLLM
        self.claudeKey = claudeKey
        self.geminiKey = geminiKey
        self.openaiKey = openaiKey
    }

    public func key(for llm: String) -> String? {
        switch llm.lowercased() {
        case "claude": return claudeKey
        case "gemini": return geminiKey
        case "openai": return openaiKey
        default: return nil
        }
    }

    // MARK: - File I/O

    public static var defaultURL: URL {
        let base = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/crashlens")
        return base.appendingPathComponent("config.json")
    }

    public static func load(from url: URL = defaultURL) throws -> CrashLensConfig {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(CrashLensConfig.self, from: data)
    }

    public func save(to url: URL = CrashLensConfig.defaultURL) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(self)
        try data.write(to: url, options: .atomic)
        // 소유자만 읽기/쓰기
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
```

**Step 4: 테스트 실행 — 통과 확인**

```bash
swift test --filter CrashLensConfigTests 2>&1 | tail -5
```
Expected: `Test run with 3 tests passed`

**Step 5: 커밋**

```bash
git add Sources/CrashLensCore/Config/CrashLensConfig.swift \
        Tests/CrashLensCoreTests/CrashLensConfigTests.swift
git commit -m "feat: add CrashLensConfig model with load/save"
```

---

## Task 2: AnalyzeCommand에 config 조회 추가

**Files:**
- Modify: `Sources/CrashLensCLI/AnalyzeCommand.swift`

config 파일의 `defaultLLM`이 있으면 `--llm` 기본값으로 사용. `resolveAPIKey`에 config 파일 조회 추가.

**Step 1: `resolveAPIKey` 수정**

`Sources/CrashLensCLI/AnalyzeCommand.swift`의 `resolveAPIKey` 함수를 아래로 교체:

```swift
private func resolveAPIKey(envVar: String) throws -> String {
    // 1. --api-key 플래그
    if let key = apiKey, !key.isEmpty { return key }
    // 2. 환경변수
    if let key = ProcessInfo.processInfo.environment[envVar], !key.isEmpty { return key }
    // 3. config 파일
    if let config = try? CrashLensConfig.load(),
       let key = config.key(for: llm), !key.isEmpty { return key }
    throw ValidationError("No API key for \(llm). Run `crashlens init` or set \(envVar).")
}
```

**Step 2: `llm` 기본값을 config에서 읽도록 수정**

`run()` 함수 시작 부분에서 `llm`이 `"none"`이고 config에 `defaultLLM`이 있으면 적용:

```swift
func run() async throws {
    // config defaultLLM 적용 (--llm 플래그가 명시적으로 전달되지 않은 경우)
    if llm == "none", let config = try? CrashLensConfig.load(), let def = config.defaultLLM {
        llm = def
    }

    guard FileManager.default.fileExists(atPath: crash) else { ... }
    // 나머지 기존 코드 동일
```

> 주의: `llm` 프로퍼티를 `var`로 선언해야 변경 가능합니다. `@Option var llm: String = "none"`은 이미 `var`이므로 OK.

**Step 3: 빌드 확인**

```bash
swift build 2>&1 | tail -5
```
Expected: `Build complete!`

**Step 4: 수동 동작 확인**

```bash
# config 없을 때 기존 동작 유지
.build/debug/crashlens analyze --crash samples/crash_01.crash --out /tmp/test-out
# LLM: none 출력 확인
```

**Step 5: 커밋**

```bash
git add Sources/CrashLensCLI/AnalyzeCommand.swift
git commit -m "feat: resolve API key and default LLM from config file"
```

---

## Task 3: `crashlens init` 커맨드

**Files:**
- Create: `Sources/CrashLensCLI/InitCommand.swift`
- Modify: `Sources/CrashLensCLI/CrashLensCommand.swift`

**Step 1: InitCommand 작성**

```swift
// Sources/CrashLensCLI/InitCommand.swift
import ArgumentParser
import CrashLensCore
import Foundation

struct InitCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "init",
        abstract: "Interactive setup: configure default LLM and API keys."
    )

    func run() async throws {
        print("CrashLens Setup")
        print("Config will be saved to: \(CrashLensConfig.defaultURL.path)")
        print("")

        // 기존 config 로드 (있으면)
        var config = (try? CrashLensConfig.load()) ?? CrashLensConfig(
            defaultLLM: nil, claudeKey: nil, geminiKey: nil, openaiKey: nil
        )

        // LLM 선택
        let llm = promptChoice(
            "Default LLM",
            options: ["claude", "gemini", "openai", "none"],
            current: config.defaultLLM
        )
        config.defaultLLM = llm == "none" ? nil : llm

        // 선택한 LLM의 key 입력
        if llm != "none" {
            let envVar: String
            let currentKey: String?
            switch llm {
            case "claude":
                envVar = "ANTHROPIC_API_KEY"
                currentKey = config.claudeKey
            case "gemini":
                envVar = "GEMINI_API_KEY"
                currentKey = config.geminiKey
            default: // openai
                envVar = "OPENAI_API_KEY"
                currentKey = config.openaiKey
            }

            let maskedCurrent = currentKey.map { mask($0) }
            let prompt = maskedCurrent != nil
                ? "API key [\(maskedCurrent!), Enter to keep]: "
                : "API key (or set \(envVar) env var): "

            print(prompt, terminator: "")
            let input = readLine(strippingNewline: true) ?? ""

            if !input.isEmpty {
                switch llm {
                case "claude": config.claudeKey = input
                case "gemini": config.geminiKey = input
                default:       config.openaiKey = input
                }
            }
        }

        try config.save()
        print("")
        print("✓ Saved to \(CrashLensConfig.defaultURL.path)")
        print("")
        print("Run: crashlens analyze --crash your.crash")
    }

    // MARK: - Helpers

    private func promptChoice(_ label: String, options: [String], current: String?) -> String {
        let optStr = options.joined(separator: "/")
        let currentHint = current.map { " [current: \($0)]" } ?? ""
        print("\(label)\(currentHint) [\(optStr)]: ", terminator: "")
        let input = (readLine(strippingNewline: true) ?? "").lowercased().trimmingCharacters(in: .whitespaces)
        if options.contains(input) { return input }
        if let current { return current }
        return options[0]
    }

    private func mask(_ key: String) -> String {
        guard key.count > 8 else { return "****" }
        return String(key.prefix(4)) + "****" + String(key.suffix(4))
    }
}
```

**Step 2: CrashLensCommand에 등록**

`Sources/CrashLensCLI/CrashLensCommand.swift` 수정:

```swift
subcommands: [AnalyzeCommand.self, EvalCommand.self, InitCommand.self, ConfigCommand.self],
```

> ConfigCommand는 Task 4에서 추가. 일단 이 시점엔 `InitCommand.self`만 추가.

```swift
subcommands: [AnalyzeCommand.self, EvalCommand.self, InitCommand.self],
```

**Step 3: 빌드 확인**

```bash
swift build 2>&1 | tail -5
```
Expected: `Build complete!`

**Step 4: 수동 동작 확인**

```bash
.build/debug/crashlens init
# 프롬프트 따라 입력 → ~/.config/crashlens/config.json 생성 확인
cat ~/.config/crashlens/config.json
ls -la ~/.config/crashlens/config.json  # 권한 -rw------- 확인
```

**Step 5: 커밋**

```bash
git add Sources/CrashLensCLI/InitCommand.swift \
        Sources/CrashLensCLI/CrashLensCommand.swift
git commit -m "feat: add crashlens init interactive setup command"
```

---

## Task 4: `crashlens config set/show` 커맨드

**Files:**
- Create: `Sources/CrashLensCLI/ConfigCommand.swift`
- Modify: `Sources/CrashLensCLI/CrashLensCommand.swift`

**Step 1: ConfigCommand 작성**

```swift
// Sources/CrashLensCLI/ConfigCommand.swift
import ArgumentParser
import CrashLensCore
import Foundation

struct ConfigCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "config",
        abstract: "Manage CrashLens configuration.",
        subcommands: [SetCommand.self, ShowCommand.self]
    )

    struct SetCommand: ParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "set",
            abstract: "Set a config value (non-interactive)."
        )

        @Option(name: .long, help: "Default LLM: claude, gemini, openai, none")
        var llm: String?

        @Option(name: .long, help: "API key for the specified LLM")
        var key: String?

        func run() throws {
            var config = (try? CrashLensConfig.load()) ?? CrashLensConfig(
                defaultLLM: nil, claudeKey: nil, geminiKey: nil, openaiKey: nil
            )

            if let llm {
                config.defaultLLM = llm == "none" ? nil : llm
                print("default_llm = \(llm)")
            }

            if let key, let llm {
                switch llm.lowercased() {
                case "claude": config.claudeKey = key
                case "gemini": config.geminiKey = key
                case "openai": config.openaiKey = key
                default: throw ValidationError("Unknown LLM: \(llm)")
                }
                print("\(llm)_key = ****")
            }

            try config.save()
            print("✓ Saved to \(CrashLensConfig.defaultURL.path)")
        }
    }

    struct ShowCommand: ParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "show",
            abstract: "Show current configuration (keys masked)."
        )

        func run() throws {
            guard let config = try? CrashLensConfig.load() else {
                print("No config found at \(CrashLensConfig.defaultURL.path)")
                print("Run `crashlens init` to set up.")
                return
            }
            print("Config: \(CrashLensConfig.defaultURL.path)")
            print("default_llm: \(config.defaultLLM ?? "(none)")")
            print("claude_key:  \(config.claudeKey.map(mask) ?? "(not set)")")
            print("gemini_key:  \(config.geminiKey.map(mask) ?? "(not set)")")
            print("openai_key:  \(config.openaiKey.map(mask) ?? "(not set)")")
        }

        private func mask(_ key: String) -> String {
            guard key.count > 8 else { return "****" }
            return String(key.prefix(4)) + "****" + String(key.suffix(4))
        }
    }
}
```

**Step 2: CrashLensCommand 서브커맨드 업데이트**

`Sources/CrashLensCLI/CrashLensCommand.swift`:

```swift
subcommands: [AnalyzeCommand.self, EvalCommand.self, InitCommand.self, ConfigCommand.self],
```

**Step 3: 빌드 확인**

```bash
swift build 2>&1 | tail -5
```
Expected: `Build complete!`

**Step 4: 수동 동작 확인**

```bash
# 비인터랙티브 설정
.build/debug/crashlens config set --llm claude --key sk-ant-test

# 확인
.build/debug/crashlens config show
# default_llm: claude
# claude_key:  sk-a****test
```

**Step 5: 커밋**

```bash
git add Sources/CrashLensCLI/ConfigCommand.swift \
        Sources/CrashLensCLI/CrashLensCommand.swift
git commit -m "feat: add crashlens config set/show subcommands"
```

---

## Task 5: 전체 흐름 검증

**Step 1: 기존 테스트 전부 통과 확인**

```bash
swift test 2>&1 | tail -10
```
Expected: 모든 테스트 pass (기존 53개 + 신규 3개)

**Step 2: config 없는 상태에서 기존 동작 유지 확인**

```bash
rm -f ~/.config/crashlens/config.json
.build/debug/crashlens analyze --crash samples/crash_01.crash --out /tmp/t1
# LLM: none 출력 확인
```

**Step 3: init → analyze 엔드-투-엔드 확인**

```bash
# init으로 설정 (none으로 테스트 — API key 없어도 동작)
echo "none" | .build/debug/crashlens init

.build/debug/crashlens analyze --crash samples/crash_01.crash --out /tmp/t2
# LLM: none (from config) 출력 확인
```

**Step 4: release 빌드**

```bash
swift build -c release 2>&1 | tail -3
```
Expected: `Build complete!`

**Step 5: README 옵션 표 업데이트**

`README.md`의 "사용법" 섹션에 init/config 예제 추가:

```markdown
# 최초 1회 설정
crashlens init

# config 확인
crashlens config show

# 이후 플래그 불필요
crashlens analyze --crash ./samples/crash_01.crash --out ./out
```

**Step 6: 최종 커밋**

```bash
git add README.md
git commit -m "docs: update README with init and config commands"
```

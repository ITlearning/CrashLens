# CrashLens v0.1 Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a Swift CLI that deterministically parses iOS crash logs, scores root-cause hypotheses, and optionally uses LLM to generate structured RCA reports.

**Architecture:** Two-target SPM package (CrashLensCore library + CrashLensCLI executable). Pipeline flows: Parser -> Redactor -> Facts -> HypothesisEngine -> Renderer. LLM is an optional final layer behind a protocol abstraction.

**Tech Stack:** Swift 6, SPM, swift-argument-parser, Foundation (Regex, JSONEncoder/Decoder, URLSession)

---

### Task 1: SPM Project Scaffold

**Files:**
- Create: `Package.swift`
- Create: `Sources/CrashLensCore/CrashLensCore.swift` (placeholder)
- Create: `Sources/CrashLensCLI/CrashLensCommand.swift`
- Create: `Tests/CrashLensCoreTests/CrashLensCoreTests.swift` (placeholder)

**Step 1: Create Package.swift**

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CrashLens",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "crashlens", targets: ["CrashLensCLI"]),
        .library(name: "CrashLensCore", targets: ["CrashLensCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.5.0"),
    ],
    targets: [
        .target(
            name: "CrashLensCore"
        ),
        .executableTarget(
            name: "CrashLensCLI",
            dependencies: [
                "CrashLensCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]
        ),
        .testTarget(
            name: "CrashLensCoreTests",
            dependencies: ["CrashLensCore"]
        ),
    ]
)
```

**Step 2: Create placeholder source files**

`Sources/CrashLensCore/CrashLensCore.swift`:
```swift
public enum CrashLensCore {
    public static let version = "0.1.0"
}
```

`Sources/CrashLensCLI/CrashLensCommand.swift`:
```swift
import ArgumentParser
import CrashLensCore

@main
struct CrashLensCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "crashlens",
        abstract: "Crash log triage automation: deterministic parsing + rule-based hypotheses + optional LLM reports.",
        version: CrashLensCore.version,
        subcommands: [AnalyzeCommand.self, EvalCommand.self],
        defaultSubcommand: AnalyzeCommand.self
    )
}

struct AnalyzeCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "analyze",
        abstract: "Analyze a crash log and generate an RCA report."
    )

    func run() throws {
        print("analyze: not yet implemented")
    }
}

struct EvalCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "eval",
        abstract: "Run regression tests against a golden set."
    )

    func run() throws {
        print("eval: not yet implemented")
    }
}
```

`Tests/CrashLensCoreTests/CrashLensCoreTests.swift`:
```swift
import Testing
@testable import CrashLensCore

@Test func versionExists() {
    #expect(!CrashLensCore.version.isEmpty)
}
```

**Step 3: Build and test**

Run: `swift build`
Expected: BUILD SUCCEEDED

Run: `swift test`
Expected: All tests passed

**Step 4: Commit**

```bash
git add Package.swift Sources/ Tests/
git commit -m "feat: scaffold SPM project with CrashLensCore + CrashLensCLI"
```

---

### Task 2: Data Models (Facts, Evidence, Hypothesis, Report)

**Files:**
- Create: `Sources/CrashLensCore/Models/Facts.swift`
- Create: `Sources/CrashLensCore/Models/Evidence.swift`
- Create: `Sources/CrashLensCore/Models/Hypothesis.swift`
- Create: `Sources/CrashLensCore/Models/Report.swift`
- Create: `Tests/CrashLensCoreTests/ModelsTests.swift`

**Step 1: Write tests for model encoding/decoding**

`Tests/CrashLensCoreTests/ModelsTests.swift`:
```swift
import Testing
import Foundation
@testable import CrashLensCore

@Test func factsRoundTrip() throws {
    let facts = AnalysisFacts(
        version: "0.1",
        input: .init(crashFile: "crash.crash", logFile: "app.log", generatedAt: "2026-02-14T12:00:00Z"),
        crash: .init(
            process: "MyApp",
            bundleID: "com.example.myapp",
            appVersion: "1.2.3",
            osVersion: "iOS 17.4",
            device: "iPhone15,2",
            exceptionType: "EXC_BAD_ACCESS (SIGSEGV)",
            terminationReason: nil,
            triggeredThread: 0
        ),
        evidence: [
            Evidence(id: "E1", type: .exception, text: "Exception Type: EXC_BAD_ACCESS (SIGSEGV)")
        ],
        notes: .init(redacted: false, redactionRules: [])
    )
    let data = try JSONEncoder().encode(facts)
    let decoded = try JSONDecoder().decode(AnalysisFacts.self, from: data)
    #expect(decoded.crash.exceptionType == "EXC_BAD_ACCESS (SIGSEGV)")
    #expect(decoded.evidence.count == 1)
    #expect(decoded.evidence[0].id == "E1")
}

@Test func hypothesisRoundTrip() throws {
    let result = HypothesisResult(
        version: "0.1",
        hypotheses: [
            Hypothesis(
                id: "H1",
                category: .memory,
                title: "Use-after-free",
                score: 0.78,
                evidenceIDs: ["E1", "F1"],
                deterministicRationale: "EXC_BAD_ACCESS + app module in top frame"
            )
        ]
    )
    let data = try JSONEncoder().encode(result)
    let decoded = try JSONDecoder().decode(HypothesisResult.self, from: data)
    #expect(decoded.hypotheses[0].score == 0.78)
    #expect(decoded.hypotheses[0].category == .memory)
}

@Test func reportRoundTrip() throws {
    let report = LLMReport(
        version: "0.1",
        summary: "EXC_BAD_ACCESS in decoder path",
        topHypotheses: [
            .init(hypothesisID: "H1", confidence: .medium, evidenceIDs: ["E1"])
        ],
        nextSteps: [
            .init(action: "add_logging", detail: "Add lifecycle logs", why: "Verify object lifetime", evidenceIDs: ["H1"])
        ],
        unknowns: ["dsym_missing"]
    )
    let data = try JSONEncoder().encode(report)
    let decoded = try JSONDecoder().decode(LLMReport.self, from: data)
    #expect(decoded.topHypotheses.count == 1)
    #expect(decoded.unknowns.contains("dsym_missing"))
}
```

**Step 2: Run tests to verify they fail**

Run: `swift test`
Expected: FAIL — types not defined

**Step 3: Implement models**

`Sources/CrashLensCore/Models/Evidence.swift`:
```swift
import Foundation

public struct Evidence: Codable, Sendable, Equatable {
    public let id: String
    public let type: EvidenceType
    public let text: String
    public var thread: Int?
    public var frameIndex: Int?
    public var module: String?
    public var symbol: String?
    public var timestamp: String?
    public var category: String?

    public init(id: String, type: EvidenceType, text: String, thread: Int? = nil,
                frameIndex: Int? = nil, module: String? = nil, symbol: String? = nil,
                timestamp: String? = nil, category: String? = nil) {
        self.id = id
        self.type = type
        self.text = text
        self.thread = thread
        self.frameIndex = frameIndex
        self.module = module
        self.symbol = symbol
        self.timestamp = timestamp
        self.category = category
    }
}

public enum EvidenceType: String, Codable, Sendable {
    case exception = "exception_line"
    case triggeredThread = "triggered_thread"
    case frame = "frame"
    case logEvent = "log_event"
    case terminationReason = "termination_reason"
    case memoryWarning = "memory_warning"
}
```

`Sources/CrashLensCore/Models/Facts.swift`:
```swift
import Foundation

public struct AnalysisFacts: Codable, Sendable {
    public let version: String
    public let input: InputInfo
    public let crash: CrashInfo
    public var evidence: [Evidence]
    public let notes: RedactionNotes

    public init(version: String = "0.1", input: InputInfo, crash: CrashInfo,
                evidence: [Evidence], notes: RedactionNotes) {
        self.version = version
        self.input = input
        self.crash = crash
        self.evidence = evidence
        self.notes = notes
    }
}

public struct InputInfo: Codable, Sendable {
    public let crashFile: String
    public let logFile: String?
    public let generatedAt: String

    public init(crashFile: String, logFile: String? = nil, generatedAt: String) {
        self.crashFile = crashFile
        self.logFile = logFile
        self.generatedAt = generatedAt
    }
}

public struct CrashInfo: Codable, Sendable {
    public let process: String?
    public let bundleID: String?
    public let appVersion: String?
    public let osVersion: String?
    public let device: String?
    public let exceptionType: String?
    public let terminationReason: String?
    public let triggeredThread: Int?

    public init(process: String? = nil, bundleID: String? = nil, appVersion: String? = nil,
                osVersion: String? = nil, device: String? = nil, exceptionType: String? = nil,
                terminationReason: String? = nil, triggeredThread: Int? = nil) {
        self.process = process
        self.bundleID = bundleID
        self.appVersion = appVersion
        self.osVersion = osVersion
        self.device = device
        self.exceptionType = exceptionType
        self.terminationReason = terminationReason
        self.triggeredThread = triggeredThread
    }
}

public struct RedactionNotes: Codable, Sendable {
    public let redacted: Bool
    public let redactionRules: [String]

    public init(redacted: Bool, redactionRules: [String]) {
        self.redacted = redacted
        self.redactionRules = redactionRules
    }
}
```

`Sources/CrashLensCore/Models/Hypothesis.swift`:
```swift
import Foundation

public struct HypothesisResult: Codable, Sendable {
    public let version: String
    public var hypotheses: [Hypothesis]

    public init(version: String = "0.1", hypotheses: [Hypothesis]) {
        self.version = version
        self.hypotheses = hypotheses
    }
}

public struct Hypothesis: Codable, Sendable {
    public let id: String
    public let category: HypothesisCategory
    public let title: String
    public var score: Double
    public var evidenceIDs: [String]
    public let deterministicRationale: String

    public init(id: String, category: HypothesisCategory, title: String, score: Double,
                evidenceIDs: [String], deterministicRationale: String) {
        self.id = id
        self.category = category
        self.title = title
        self.score = score
        self.evidenceIDs = evidenceIDs
        self.deterministicRationale = deterministicRationale
    }
}

public enum HypothesisCategory: String, Codable, Sendable, CaseIterable {
    case memory
    case watchdog
    case oom
    case concurrency
    case network
    case assertion
}
```

`Sources/CrashLensCore/Models/Report.swift`:
```swift
import Foundation

public struct LLMReport: Codable, Sendable {
    public let version: String
    public let summary: String
    public let topHypotheses: [ReportHypothesis]
    public let nextSteps: [NextStep]
    public let unknowns: [String]

    public init(version: String = "0.1", summary: String, topHypotheses: [ReportHypothesis],
                nextSteps: [NextStep], unknowns: [String]) {
        self.version = version
        self.summary = summary
        self.topHypotheses = topHypotheses
        self.nextSteps = nextSteps
        self.unknowns = unknowns
    }
}

public struct ReportHypothesis: Codable, Sendable {
    public let hypothesisID: String
    public let confidence: Confidence
    public let evidenceIDs: [String]

    public init(hypothesisID: String, confidence: Confidence, evidenceIDs: [String]) {
        self.hypothesisID = hypothesisID
        self.confidence = confidence
        self.evidenceIDs = evidenceIDs
    }
}

public enum Confidence: String, Codable, Sendable {
    case high, medium, low
}

public struct NextStep: Codable, Sendable {
    public let action: String
    public let detail: String
    public let why: String
    public let evidenceIDs: [String]

    public init(action: String, detail: String, why: String, evidenceIDs: [String]) {
        self.action = action
        self.detail = detail
        self.why = why
        self.evidenceIDs = evidenceIDs
    }
}
```

**Step 4: Run tests**

Run: `swift test`
Expected: All tests passed

**Step 5: Commit**

```bash
git add Sources/CrashLensCore/Models/ Tests/CrashLensCoreTests/ModelsTests.swift
git commit -m "feat: add data models (Facts, Evidence, Hypothesis, Report)"
```

---

### Task 3: Sample Crash File + CrashParser

**Files:**
- Create: `samples/crash_01.crash` (sample unsymbolicated crash log)
- Create: `Sources/CrashLensCore/Parser/CrashParser.swift`
- Create: `Tests/CrashLensCoreTests/CrashParserTests.swift`

**Step 1: Create sample crash file**

`samples/crash_01.crash`: Use a realistic Apple-format crash log with sections: Header, Exception Information, Threads, Binary Images. Redact all real data. Must contain:
- Process/bundle info header
- Exception Type: EXC_BAD_ACCESS (SIGSEGV)
- Triggered by Thread: 0
- Thread 0 with 5+ frames (mix of app module + system frameworks)
- At least one more thread
- Binary Images section

**Step 2: Write CrashParser tests**

`Tests/CrashLensCoreTests/CrashParserTests.swift`:
```swift
import Testing
import Foundation
@testable import CrashLensCore

@Test func parseExceptionType() throws {
    let crash = """
    Exception Type: EXC_BAD_ACCESS (SIGSEGV)
    Exception Subtype: KERN_INVALID_ADDRESS at 0x0000000000000010
    """
    let parser = CrashParser()
    let result = try parser.parse(crash)
    #expect(result.crash.exceptionType == "EXC_BAD_ACCESS (SIGSEGV)")
}

@Test func parseTriggeredThread() throws {
    let crash = """
    Exception Type: EXC_BAD_ACCESS (SIGSEGV)
    Triggered by Thread: 3
    """
    let parser = CrashParser()
    let result = try parser.parse(crash)
    #expect(result.crash.triggeredThread == 3)
}

@Test func parseProcessInfo() throws {
    let crash = """
    Process: MyApp [1234]
    Path: /private/var/containers/Bundle/Application/.../MyApp.app/MyApp
    Identifier: com.example.myapp
    Version: 1.2.3 (100)
    OS Version: iPhone OS 17.4 (21E219)
    """
    let parser = CrashParser()
    let result = try parser.parse(crash)
    #expect(result.crash.process == "MyApp")
    #expect(result.crash.bundleID == "com.example.myapp")
    #expect(result.crash.appVersion == "1.2.3 (100)")
}

@Test func parseThreadFrames() throws {
    let crash = """
    Exception Type: EXC_BAD_ACCESS (SIGSEGV)
    Triggered by Thread: 0

    Thread 0 Crashed:
    0   MyApp                   0x0000000100abc123 0x100000000 + 11256099
    1   MyApp                   0x0000000100abd456 0x100000000 + 11260000
    2   UIKitCore               0x00000001a2345678 0x1a2000000 + 3430008
    """
    let parser = CrashParser()
    let result = try parser.parse(crash)
    let frames = result.evidence.filter { $0.type == .frame }
    #expect(frames.count >= 2)
    #expect(frames[0].module == "MyApp")
    #expect(frames[0].thread == 0)
}

@Test func parseTerminationReason() throws {
    let crash = """
    Exception Type: EXC_CRASH (SIGKILL)
    Termination Reason: Namespace SPRINGBOARD, Code 0x8badf00d
    """
    let parser = CrashParser()
    let result = try parser.parse(crash)
    #expect(result.crash.terminationReason?.contains("8badf00d") == true)
}

@Test func parseSampleFile() throws {
    let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("samples/crash_01.crash")
    let content = try String(contentsOf: url, encoding: .utf8)
    let parser = CrashParser()
    let result = try parser.parse(content)
    #expect(result.crash.exceptionType != nil)
    #expect(result.crash.triggeredThread != nil)
    #expect(!result.evidence.isEmpty)
}
```

**Step 3: Run tests to verify they fail**

Run: `swift test --filter CrashParserTests`
Expected: FAIL — CrashParser not defined

**Step 4: Implement CrashParser**

`Sources/CrashLensCore/Parser/CrashParser.swift`:

The parser should:
1. Extract header fields (Process, Identifier, Version, OS Version) using line-by-line regex
2. Extract Exception Type, Exception Subtype, Termination Reason
3. Extract Triggered by Thread number
4. Parse crashed thread frames: `index  module  address  symbol_or_offset`
5. Build evidence array with unique IDs (E1 for exception, F1..FN for frames)
6. Return partial `AnalysisFacts` (input/notes filled by caller)

Key implementation points:
- Use Swift Regex (`/pattern/`) for each field extraction
- Identify crashed thread section by looking for "Thread N Crashed:" or "Thread N name:...Crashed"
- Parse frames with regex: `/^\s*(\d+)\s+(\S+)\s+(0x[0-9a-fA-F]+)\s+(.+)$/`
- Top 10 frames from crashed thread only (v0.1)

**Step 5: Run tests**

Run: `swift test --filter CrashParserTests`
Expected: All tests passed

**Step 6: Commit**

```bash
git add Sources/CrashLensCore/Parser/CrashParser.swift Tests/CrashLensCoreTests/CrashParserTests.swift samples/
git commit -m "feat: add CrashParser with crash log parsing and evidence extraction"
```

---

### Task 4: LogParser

**Files:**
- Create: `samples/app_01.log` (sample app log)
- Create: `Sources/CrashLensCore/Parser/LogParser.swift`
- Create: `Tests/CrashLensCoreTests/LogParserTests.swift`

**Step 1: Create sample log file**

`samples/app_01.log`: Timestamped log lines with categories. Include:
- `[stream] RTMP reconnect start`
- `[stream] ABR switch: 720p -> 480p`
- `[network] connection timeout`
- `[memory] didReceiveMemoryWarning`
- Normal info logs as noise

**Step 2: Write LogParser tests**

Test that LogParser:
- Extracts timestamped events as Evidence with type `.logEvent`
- Assigns IDs L1, L2, ...
- Filters for relevant categories (stream, network, memory, error)
- Handles empty/missing log file gracefully (returns empty evidence)

**Step 3: Implement LogParser**

Parse each line looking for pattern: `[timestamp] [category] message`
Filter for categories: stream, network, memory, error, crash, warning
Create Evidence entries with `.logEvent` type

**Step 4: Run tests, commit**

```bash
git commit -m "feat: add LogParser for app log event extraction"
```

---

### Task 5: Redactor (PII Masking)

**Files:**
- Create: `Sources/CrashLensCore/Redaction/Redactor.swift`
- Create: `Tests/CrashLensCoreTests/RedactorTests.swift`

**Step 1: Write tests**

Test that Redactor:
- Replaces `/Users/username/...` with `/Users/<redacted>/...`
- Replaces email addresses with `<redacted_email>`
- Replaces `Bearer xxx` / `api_key=xxx` with `<redacted_secret>`
- Replaces IP addresses with `<redacted_ip>`
- Leaves non-sensitive text unchanged
- Works on Evidence text fields

**Step 2: Implement Redactor**

Apply regex replacements to Evidence.text fields. Return new Evidence array + RedactionNotes.

**Step 3: Run tests, commit**

```bash
git commit -m "feat: add Redactor for PII masking in evidence"
```

---

### Task 6: HypothesisEngine (Rule-Based Scoring)

**Files:**
- Create: `Sources/CrashLensCore/Engine/HypothesisEngine.swift`
- Create: `Tests/CrashLensCoreTests/HypothesisEngineTests.swift`

**Step 1: Write tests**

```swift
@Test func excBadAccessProducesMemoryHypothesis() {
    let facts = makeFactsWith(exceptionType: "EXC_BAD_ACCESS (SIGSEGV)")
    let engine = HypothesisEngine()
    let result = engine.analyze(facts)
    let memoryH = result.hypotheses.first { $0.category == .memory }
    #expect(memoryH != nil)
    #expect(memoryH!.score >= 0.5)
}

@Test func watchdogTerminationProducesWatchdogHypothesis() {
    let facts = makeFactsWith(terminationReason: "Namespace SPRINGBOARD, Code 0x8badf00d")
    let engine = HypothesisEngine()
    let result = engine.analyze(facts)
    let watchdogH = result.hypotheses.first { $0.category == .watchdog }
    #expect(watchdogH != nil)
    #expect(watchdogH!.score >= 0.6)
}

@Test func hypothesesAreSortedByScore() {
    // provide signals for multiple categories
    let engine = HypothesisEngine()
    let result = engine.analyze(factsWithMultipleSignals)
    let scores = result.hypotheses.map(\.score)
    #expect(scores == scores.sorted(by: >))
}

@Test func evidenceIDsReferenceExistingEvidence() {
    let facts = makeFactsWith(exceptionType: "EXC_BAD_ACCESS (SIGSEGV)")
    let engine = HypothesisEngine()
    let result = engine.analyze(facts)
    let validIDs = Set(facts.evidence.map(\.id))
    for h in result.hypotheses {
        for eid in h.evidenceIDs {
            #expect(validIDs.contains(eid))
        }
    }
}
```

**Step 2: Implement HypothesisEngine**

Rules from design doc:
- Score accumulators per category
- Check exceptionType, terminationReason, log events, frame modules
- Sort by score descending, assign IDs H1..HN
- Generate deterministic rationale strings

**Step 3: Run tests, commit**

```bash
git commit -m "feat: add HypothesisEngine with rule-based scoring"
```

---

### Task 7: MarkdownRenderer (Deterministic, No LLM)

**Files:**
- Create: `Sources/CrashLensCore/Renderer/MarkdownRenderer.swift`
- Create: `Tests/CrashLensCoreTests/MarkdownRendererTests.swift`

**Step 1: Write tests**

Test that MarkdownRenderer:
- Generates valid markdown with sections: Summary, Crash Info, Evidence, Hypotheses, Next Steps
- Includes hypothesis scores and evidence references
- Works with facts + hypotheses only (no LLM report)

**Step 2: Implement MarkdownRenderer**

Template-based markdown generation. Sections:
- `# CrashLens Report`
- `## Crash Info` (process, version, exception, device, OS)
- `## Evidence` (table of evidence items)
- `## Hypotheses` (sorted by score, with rationale and evidence refs)
- `## Recommended Next Steps` (derived from top hypotheses)
- `## Unknowns` (missing info)

**Step 3: Run tests, commit**

```bash
git commit -m "feat: add MarkdownRenderer for deterministic report generation"
```

---

### Task 8: LLMProvider Protocol + MockProvider

**Files:**
- Create: `Sources/CrashLensCore/LLM/LLMProvider.swift`
- Create: `Sources/CrashLensCore/LLM/MockProvider.swift`
- Create: `Tests/CrashLensCoreTests/LLMProviderTests.swift`

**Step 1: Write tests**

Test that:
- MockProvider returns a valid LLMReport
- MockProvider report passes schema validation (all evidence_ids exist in input)
- LLMProvider protocol has `generate(facts:hypotheses:) async throws -> LLMReport`

**Step 2: Implement**

`LLMProvider.swift`:
```swift
public protocol LLMProvider: Sendable {
    func generate(facts: AnalysisFacts, hypotheses: HypothesisResult) async throws -> LLMReport
}
```

`MockProvider.swift`: Returns a fixed LLMReport constructed from input hypotheses (top 3 → report hypotheses, generate generic next_steps, include standard unknowns).

**Step 3: Run tests, commit**

```bash
git commit -m "feat: add LLMProvider protocol and MockProvider"
```

---

### Task 9: Pipeline Orchestration

**Files:**
- Create: `Sources/CrashLensCore/Pipeline.swift`
- Create: `Tests/CrashLensCoreTests/PipelineTests.swift`

**Step 1: Write tests**

Test Pipeline:
- With `llmProvider: nil` → produces facts.json + hypotheses.json + report.md
- With `llmProvider: MockProvider()` → also produces report.json
- File outputs are valid JSON/Markdown

**Step 2: Implement Pipeline**

```swift
public struct Pipeline: Sendable {
    public let llmProvider: (any LLMProvider)?
    public let redact: Bool

    public func run(crashPath: String, logPath: String?, outputDir: String) async throws -> PipelineResult
}
```

Flow:
1. Read crash file → CrashParser.parse()
2. Read log file (if provided) → LogParser.parse()
3. Merge evidence, apply Redactor if enabled
4. Build AnalysisFacts
5. Run HypothesisEngine
6. Generate report.md via MarkdownRenderer
7. If llmProvider != nil: generate report.json, validate schema, fallback on failure
8. Write all outputs to outputDir

**Step 3: Run tests, commit**

```bash
git commit -m "feat: add Pipeline orchestration"
```

---

### Task 10: CLI Commands (analyze + eval)

**Files:**
- Modify: `Sources/CrashLensCLI/CrashLensCommand.swift`
- Create: `Sources/CrashLensCLI/AnalyzeCommand.swift`
- Create: `Sources/CrashLensCLI/EvalCommand.swift`

**Step 1: Implement AnalyzeCommand**

Options:
- `--crash` (required): Path to .crash file
- `--logs` (optional): Path to app log file
- `--out` (default: `./out`): Output directory
- `--llm` (default: `none`): none | mock
- `--format` (default: `both`): md | json | both
- `--no-redact`: Disable redaction

Run Pipeline with parsed options, print summary to stdout.

**Step 2: Implement EvalCommand**

Options:
- `--suite` (required): Path to golden set directory
- `--llm` (default: `mock`): mock only for eval

For each case directory in suite:
1. Run Pipeline on input.crash + input.log
2. Compare output facts.json with expected_facts.json (check required fields match)
3. Compare hypotheses (check categories present, evidence IDs valid)
4. Report pass/fail per case, exit 1 if any fail

**Step 3: Build and test manually**

Run: `swift build`
Run: `.build/debug/crashlens analyze --crash samples/crash_01.crash --out /tmp/crashlens-test --llm none`
Expected: facts.json + hypotheses.json + report.md in output dir

**Step 4: Commit**

```bash
git commit -m "feat: implement analyze and eval CLI commands"
```

---

### Task 11: Golden Set (5 Cases)

**Files:**
- Create: `golden/case_01_exc_bad_access/input.crash`
- Create: `golden/case_01_exc_bad_access/input.log`
- Create: `golden/case_01_exc_bad_access/expected_facts.json`
- Create: `golden/case_01_exc_bad_access/expected_hypotheses.json`
- Create: `golden/case_02_sigabrt_fatalerror/...` (same structure)
- Create: `golden/case_03_watchdog_mainthread/...`
- Create: `golden/case_04_oom/...`
- Create: `golden/case_05_network_reconnect/...`

**Step 1: Create 5 sample crash + log files**

Each case targets a different crash category:
1. EXC_BAD_ACCESS (memory)
2. SIGABRT + fatalError (assertion)
3. 0x8badf00d watchdog (watchdog/main thread hang)
4. Jetsam/OOM (oom)
5. Network reconnect storm + crash (network/concurrency)

**Step 2: Run pipeline on each, review outputs, save as expected**

Run pipeline on each input, manually review the output, save as expected_facts.json and expected_hypotheses.json.

**Step 3: Run eval**

Run: `.build/debug/crashlens eval --suite ./golden --llm mock`
Expected: All 5 cases PASS

**Step 4: Commit**

```bash
git commit -m "feat: add golden set with 5 eval cases"
```

---

### Task 12: Integration Test + Final Polish

**Files:**
- Modify: `Tests/CrashLensCoreTests/` (add integration test)
- Clean up any compiler warnings

**Step 1: Add integration test**

Test full pipeline end-to-end with sample crash file, verify all output files are generated and valid.

**Step 2: Run full test suite**

Run: `swift test`
Expected: All tests passed

**Step 3: Final commit**

```bash
git commit -m "feat: add integration tests, polish v0.1"
```

---

## Task Assignment (Alternating with Codex)

Suggested split for "번갈아 구현":

| Task | Owner | Reason |
|------|-------|--------|
| 1. SPM Scaffold | Claude Code | Project setup |
| 2. Data Models | Codex | Straightforward Codable structs |
| 3. CrashParser | Claude Code | Complex regex, needs iteration |
| 4. LogParser | Codex | Similar pattern to CrashParser |
| 5. Redactor | Codex | Regex replacements |
| 6. HypothesisEngine | Claude Code | Core business logic |
| 7. MarkdownRenderer | Codex | Template generation |
| 8. LLMProvider + Mock | Claude Code | Protocol design |
| 9. Pipeline | Claude Code | Orchestration |
| 10. CLI Commands | Codex | ArgumentParser wiring |
| 11. Golden Set | Claude Code | Requires domain knowledge |
| 12. Integration Test | Codex | Final verification |

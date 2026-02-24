import ArgumentParser
import CrashLensCore
import Foundation

struct AnalyzeCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "analyze",
        abstract: "Analyze a crash log and generate an RCA report."
    )

    @Option(name: .long, help: "Path to crash file (omit to read from stdin)")
    var crash: String?

    @Option(name: .long, help: "Path to app log file (optional)")
    var logs: String?

    @Option(name: .long, help: "Output directory (default: ./out)")
    var out: String = "./out"

    @Option(name: .long, help: "LLM mode: none, mock, claude, gemini, openai")
    var llm: String = "none"

    @Option(name: .long, help: "API key (or set ANTHROPIC_API_KEY / GEMINI_API_KEY / OPENAI_API_KEY)")
    var apiKey: String?

    @Option(name: .long, help: "Model override (e.g. gpt-5.2-codex, claude-opus-4-6, gemini-2.0-flash)")
    var model: String?

    @Flag(name: .long, inversion: .prefixedNo, help: "Enable PII redaction (default: true)")
    var redact: Bool = true

    func run() async throws {
        // Apply defaultLLM from config if --llm was not explicitly passed
        var effectiveLLM = llm
        if effectiveLLM == "none",
           let config = try? CrashLensConfig.load(),
           let def = config.defaultLLM, !def.isEmpty {
            effectiveLLM = def
        }

        if let logs, !FileManager.default.fileExists(atPath: logs) {
            throw ValidationError("Log file not found: \(logs)")
        }

        let provider: (any LLMProvider)? = try resolveProvider(llm: effectiveLLM)
        let pipeline = Pipeline(llmProvider: provider, redact: redact)

        print("CrashLens v\(CrashLensCore.version)")
        if let crash { print("Analyzing: \(crash)") } else { print("Analyzing: <stdin>") }
        if let logs { print("Logs: \(logs)") }
        print("LLM: \(effectiveLLM)")
        print("Redaction: \(redact ? "enabled" : "disabled")")
        print("Output: \(out)")
        print("---")

        let result: PipelineResult
        if let crash {
            guard FileManager.default.fileExists(atPath: crash) else {
                throw ValidationError("Crash file not found: \(crash)")
            }
            result = try await pipeline.run(crashPath: crash, logPath: logs, outputDir: out)
        } else {
            let stdinContent = String(bytes: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8) ?? ""
            guard !stdinContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw ValidationError("No input: provide --crash <file> or pipe crash text via stdin.")
            }
            result = try await pipeline.run(crashContent: stdinContent, logPath: logs, outputDir: out)
        }

        print("Exception: \(result.facts.crash.exceptionType ?? "unknown")")
        print("Triggered Thread: \(result.facts.crash.triggeredThread.map(String.init) ?? "unknown")")
        print("Evidence count: \(result.facts.evidence.count)")
        print("Hypotheses: \(result.hypotheses.hypotheses.count)")
        for h in result.hypotheses.hypotheses.prefix(3) {
            print("  [\(h.id)] \(h.category.rawValue) (score: \(String(format: "%.2f", h.score))): \(h.title)")
        }
        print("---")
        print("Output files:")
        print("  facts.json")
        print("  hypotheses.json")
        print("  report.md")
        if result.report != nil { print("  report.json") }
        print("Done.")
    }

    private func resolveProvider(llm effectiveLLM: String) throws -> (any LLMProvider)? {
        switch effectiveLLM.lowercased() {
        case "none":
            return nil
        case "mock":
            return MockProvider()
        case "claude":
            let key = try resolveAPIKey(envVar: "ANTHROPIC_API_KEY", llm: effectiveLLM)
            return ClaudeProvider(apiKey: key, model: model ?? "claude-sonnet-4-6")
        case "gemini":
            let key = try resolveAPIKey(envVar: "GEMINI_API_KEY", llm: effectiveLLM)
            return GeminiProvider(apiKey: key, model: model ?? "gemini-2.0-flash")
        case "openai":
            let key = try resolveAPIKey(envVar: "OPENAI_API_KEY", llm: effectiveLLM)
            return OpenAIProvider(apiKey: key, model: model ?? "gpt-4o")
        default:
            throw ValidationError("Unknown LLM: \(effectiveLLM). Use none, mock, claude, gemini, or openai.")
        }
    }

    private func resolveAPIKey(envVar: String, llm effectiveLLM: String) throws -> String {
        if let key = apiKey, !key.isEmpty { return key }
        if let key = ProcessInfo.processInfo.environment[envVar], !key.isEmpty { return key }
        if let config = try? CrashLensConfig.load(),
           let key = config.key(for: effectiveLLM), !key.isEmpty { return key }
        throw ValidationError("No API key for \(effectiveLLM). Run `crashlens init` or set \(envVar).")
    }
}

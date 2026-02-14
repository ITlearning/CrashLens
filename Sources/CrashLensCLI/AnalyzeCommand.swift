import ArgumentParser
import CrashLensCore
import Foundation

struct AnalyzeCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "analyze",
        abstract: "Analyze a crash log and generate an RCA report."
    )

    @Option(name: .long, help: "Path to .crash file")
    var crash: String

    @Option(name: .long, help: "Path to app log file (optional)")
    var logs: String?

    @Option(name: .long, help: "Output directory (default: ./out)")
    var out: String = "./out"

    @Option(name: .long, help: "LLM mode: none, mock")
    var llm: String = "none"

    @Flag(name: .long, inversion: .prefixedNo, help: "Enable PII redaction (default: true)")
    var redact: Bool = true

    func run() async throws {
        // Validate crash file exists
        guard FileManager.default.fileExists(atPath: crash) else {
            throw ValidationError("Crash file not found: \(crash)")
        }

        // Validate log file exists (if provided)
        if let logs, !FileManager.default.fileExists(atPath: logs) {
            throw ValidationError("Log file not found: \(logs)")
        }

        // Select LLM provider
        let provider: (any LLMProvider)?
        switch llm.lowercased() {
        case "none":
            provider = nil
        case "mock":
            provider = MockProvider()
        default:
            throw ValidationError("Unknown LLM mode: \(llm). Use 'none' or 'mock'.")
        }

        let pipeline = Pipeline(llmProvider: provider, redact: redact)

        print("CrashLens v\(CrashLensCore.version)")
        print("Analyzing: \(crash)")
        if let logs {
            print("Logs: \(logs)")
        }
        print("LLM: \(llm)")
        print("Redaction: \(redact ? "enabled" : "disabled")")
        print("Output: \(out)")
        print("---")

        let result = try await pipeline.run(
            crashPath: crash,
            logPath: logs,
            outputDir: out
        )

        // Summary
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
        if result.report != nil {
            print("  report.json")
        }
        print("Done.")
    }
}

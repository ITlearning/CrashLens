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

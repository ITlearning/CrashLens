import ArgumentParser
import CrashLensCore

@main
struct CrashLensCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "crashlens",
        abstract: "Crash log triage automation: deterministic parsing + rule-based hypotheses + optional LLM reports.",
        version: CrashLensCore.version,
        subcommands: [AnalyzeCommand.self, EvalCommand.self, InitCommand.self, ConfigCommand.self],
        defaultSubcommand: AnalyzeCommand.self
    )
}

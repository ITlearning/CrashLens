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
            var config = (try? CrashLensConfig.load()) ?? CrashLensConfig()

            if let llm {
                config.defaultLLM = llm == "none" ? nil : llm
                print("default_llm = \(llm)")
            }

            if let key, let llm {
                switch llm.lowercased() {
                case "claude": config.claudeKey = key
                case "gemini": config.geminiKey = key
                case "openai": config.openaiKey = key
                default: throw ValidationError("Unknown LLM: \(llm). Use claude, gemini, or openai.")
                }
                print("\(llm)_key = ****")
            }

            try config.save()
            print("✓ Saved to \(CrashLensConfig.defaultURL.path(percentEncoded: false))")
        }
    }

    struct ShowCommand: ParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "show",
            abstract: "Show current configuration (keys masked)."
        )

        func run() throws {
            guard let config = try? CrashLensConfig.load() else {
                print("No config found at \(CrashLensConfig.defaultURL.path(percentEncoded: false))")
                print("Run `crashlens init` to set up.")
                return
            }
            print("Config: \(CrashLensConfig.defaultURL.path(percentEncoded: false))")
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

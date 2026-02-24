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
        print("Config will be saved to: \(CrashLensConfig.defaultURL.path(percentEncoded: false))")
        print("")

        var config = (try? CrashLensConfig.load()) ?? CrashLensConfig()

        let llm = promptChoice(
            "Default LLM",
            options: ["claude", "gemini", "openai", "none"],
            current: config.defaultLLM
        )
        config.defaultLLM = llm == "none" ? nil : llm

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
            default:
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
        print("✓ Saved to \(CrashLensConfig.defaultURL.path(percentEncoded: false))")
        print("")
        print("Run: crashlens analyze --crash your.crash")
    }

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

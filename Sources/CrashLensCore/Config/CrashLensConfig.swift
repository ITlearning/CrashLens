import Foundation

public struct CrashLensConfig: Codable {
    public var defaultLLM: String?
    public var claudeKey: String?
    public var geminiKey: String?
    public var openaiKey: String?

    public init(defaultLLM: String? = nil, claudeKey: String? = nil, geminiKey: String? = nil, openaiKey: String? = nil) {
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

    public static func mask(_ key: String) -> String {
        guard key.count > 8 else { return "****" }
        return String(key.prefix(4)) + "****" + String(key.suffix(4))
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
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path(percentEncoded: false))
    }
}

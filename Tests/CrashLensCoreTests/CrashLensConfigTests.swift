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
    let attrs = try FileManager.default.attributesOfItem(atPath: fileURL.path(percentEncoded: false))
    let perms = attrs[.posixPermissions] as? Int
    #expect(perms == 0o600)
}

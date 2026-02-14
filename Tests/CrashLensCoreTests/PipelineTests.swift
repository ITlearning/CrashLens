import Testing
import Foundation
@testable import CrashLensCore

@Test func pipelineWithoutLLM() async throws {
    let outputDir = FileManager.default.temporaryDirectory
        .appendingPathComponent("crashlens-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: outputDir) }

    let crashURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("samples/crash_01.crash")
    let logURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("samples/app_01.log")

    let pipeline = Pipeline(llmProvider: nil, redact: true)
    let result = try await pipeline.run(
        crashPath: crashURL.path,
        logPath: logURL.path,
        outputDir: outputDir.path
    )

    // facts.json should exist
    let factsPath = outputDir.appendingPathComponent("facts.json")
    #expect(FileManager.default.fileExists(atPath: factsPath.path))

    // hypotheses.json should exist
    let hypothesesPath = outputDir.appendingPathComponent("hypotheses.json")
    #expect(FileManager.default.fileExists(atPath: hypothesesPath.path))

    // report.md should exist
    let reportMDPath = outputDir.appendingPathComponent("report.md")
    #expect(FileManager.default.fileExists(atPath: reportMDPath.path))

    // report.json should NOT exist (no LLM)
    let reportJSONPath = outputDir.appendingPathComponent("report.json")
    #expect(!FileManager.default.fileExists(atPath: reportJSONPath.path))

    // Validate facts
    #expect(result.facts.crash.exceptionType != nil)
    #expect(!result.facts.evidence.isEmpty)
    #expect(!result.hypotheses.hypotheses.isEmpty)
}

@Test func pipelineWithMockLLM() async throws {
    let outputDir = FileManager.default.temporaryDirectory
        .appendingPathComponent("crashlens-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: outputDir) }

    let crashURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("samples/crash_01.crash")

    let pipeline = Pipeline(llmProvider: MockProvider(), redact: false)
    let result = try await pipeline.run(
        crashPath: crashURL.path,
        logPath: nil,
        outputDir: outputDir.path
    )

    // report.json should exist with mock LLM
    let reportJSONPath = outputDir.appendingPathComponent("report.json")
    #expect(FileManager.default.fileExists(atPath: reportJSONPath.path))

    // Validate report
    #expect(result.report != nil)
    #expect(result.report!.topHypotheses.count > 0)
}

@Test func pipelineOutputsAreValidJSON() async throws {
    let outputDir = FileManager.default.temporaryDirectory
        .appendingPathComponent("crashlens-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: outputDir) }

    let crashURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("samples/crash_01.crash")

    let pipeline = Pipeline(llmProvider: MockProvider(), redact: false)
    _ = try await pipeline.run(crashPath: crashURL.path, logPath: nil, outputDir: outputDir.path)

    // Verify facts.json is valid
    let factsData = try Data(contentsOf: outputDir.appendingPathComponent("facts.json"))
    let facts = try JSONDecoder().decode(AnalysisFacts.self, from: factsData)
    #expect(facts.version == "0.1")

    // Verify hypotheses.json is valid
    let hypData = try Data(contentsOf: outputDir.appendingPathComponent("hypotheses.json"))
    let hyp = try JSONDecoder().decode(HypothesisResult.self, from: hypData)
    #expect(!hyp.hypotheses.isEmpty)

    // Verify report.json is valid
    let reportData = try Data(contentsOf: outputDir.appendingPathComponent("report.json"))
    let report = try JSONDecoder().decode(LLMReport.self, from: reportData)
    #expect(!report.summary.isEmpty)
}

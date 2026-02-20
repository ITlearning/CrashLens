import Testing
import Foundation
@testable import CrashLensCore

private func minimalFacts() -> AnalysisFacts {
    AnalysisFacts(
        input: .init(crashFile: "test.crash", generatedAt: "2026-02-20T00:00:00Z"),
        crash: .init(process: "TestApp", exceptionType: "EXC_BAD_ACCESS", triggeredThread: 0),
        evidence: [
            Evidence(id: "E1", type: .exception, text: "EXC_BAD_ACCESS (SIGSEGV)"),
            Evidence(id: "F1", type: .frame, text: "0 TestApp 0x100abc", thread: 0, frameIndex: 0, module: "TestApp"),
        ],
        notes: .init(redacted: false, redactionRules: [])
    )
}

private func minimalHypotheses() -> HypothesisResult {
    HypothesisResult(hypotheses: [
        Hypothesis(id: "H1", category: .memory, title: "Use-after-free", score: 0.9,
                   evidenceIDs: ["E1"], deterministicRationale: "EXC_BAD_ACCESS"),
    ])
}

@Test func promptContainsRawText() {
    let (_, user) = LLMPromptBuilder.build(
        facts: minimalFacts(),
        hypotheses: minimalHypotheses(),
        rawText: "CRASH LOG CONTENT HERE"
    )
    #expect(user.contains("CRASH LOG CONTENT HERE"))
}

@Test func promptContainsEvidenceIDs() {
    let (_, user) = LLMPromptBuilder.build(
        facts: minimalFacts(),
        hypotheses: minimalHypotheses(),
        rawText: ""
    )
    #expect(user.contains("E1"))
    #expect(user.contains("F1"))
}

@Test func promptContainsHypothesisIDs() {
    let (_, user) = LLMPromptBuilder.build(
        facts: minimalFacts(),
        hypotheses: minimalHypotheses(),
        rawText: ""
    )
    #expect(user.contains("H1"))
}

@Test func systemPromptMentionsJSON() {
    let (system, _) = LLMPromptBuilder.build(
        facts: minimalFacts(),
        hypotheses: minimalHypotheses(),
        rawText: ""
    )
    #expect(system.contains("JSON"))
}

@Test func parseReportFromCleanJSON() throws {
    let json = """
    {
      "version": "0.1",
      "summary": "App crashed due to bad memory access",
      "topHypotheses": [
        {"hypothesisID": "H1", "confidence": "high", "evidenceIDs": ["E1"]}
      ],
      "nextSteps": [
        {"action": "enable_asan", "detail": "Run with ASan", "why": "Detect memory issues", "evidenceIDs": ["H1"]}
      ],
      "unknowns": ["dSYM not available"]
    }
    """
    let report = try LLMPromptBuilder.parseReport(from: json)
    #expect(report.summary == "App crashed due to bad memory access")
    #expect(report.topHypotheses.count == 1)
    #expect(report.topHypotheses[0].hypothesisID == "H1")
    #expect(report.topHypotheses[0].confidence == .high)
}

@Test func parseReportStripsMarkdownFences() throws {
    let json = """
    ```json
    {
      "version": "0.1",
      "summary": "Memory crash",
      "topHypotheses": [],
      "nextSteps": [],
      "unknowns": []
    }
    ```
    """
    let report = try LLMPromptBuilder.parseReport(from: json)
    #expect(report.summary == "Memory crash")
}

@Test func parseReportThrowsOnInvalidJSON() {
    #expect(throws: (any Error).self) {
        try LLMPromptBuilder.parseReport(from: "not json at all")
    }
}

@Test func rawTextTruncatedAt8000Chars() {
    let longText = String(repeating: "x", count: 10000)
    let (_, user) = LLMPromptBuilder.build(
        facts: minimalFacts(),
        hypotheses: minimalHypotheses(),
        rawText: longText
    )
    #expect(user.contains("(truncated)"))
}

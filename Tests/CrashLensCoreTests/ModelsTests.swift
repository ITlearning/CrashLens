import Testing
import Foundation
@testable import CrashLensCore

@Test func factsRoundTrip() throws {
    let facts = AnalysisFacts(
        input: .init(crashFile: "crash.crash", logFile: "app.log", generatedAt: "2026-02-14T12:00:00Z"),
        crash: .init(
            process: "MyApp",
            bundleID: "com.example.myapp",
            appVersion: "1.2.3",
            osVersion: "iOS 17.4",
            device: "iPhone15,2",
            exceptionType: "EXC_BAD_ACCESS (SIGSEGV)",
            terminationReason: nil,
            triggeredThread: 0
        ),
        evidence: [
            Evidence(id: "E1", type: .exception, text: "Exception Type: EXC_BAD_ACCESS (SIGSEGV)")
        ],
        notes: .init(redacted: false, redactionRules: [])
    )
    let data = try JSONEncoder().encode(facts)
    let decoded = try JSONDecoder().decode(AnalysisFacts.self, from: data)
    #expect(decoded.crash.exceptionType == "EXC_BAD_ACCESS (SIGSEGV)")
    #expect(decoded.evidence.count == 1)
    #expect(decoded.evidence[0].id == "E1")
}

@Test func hypothesisRoundTrip() throws {
    let result = HypothesisResult(
        hypotheses: [
            Hypothesis(
                id: "H1",
                category: .memory,
                title: "Use-after-free",
                score: 0.78,
                evidenceIDs: ["E1", "F1"],
                deterministicRationale: "EXC_BAD_ACCESS + app module in top frame"
            )
        ]
    )
    let data = try JSONEncoder().encode(result)
    let decoded = try JSONDecoder().decode(HypothesisResult.self, from: data)
    #expect(decoded.hypotheses[0].score == 0.78)
    #expect(decoded.hypotheses[0].category == .memory)
}

@Test func reportRoundTrip() throws {
    let report = LLMReport(
        summary: "EXC_BAD_ACCESS in decoder path",
        topHypotheses: [
            .init(hypothesisID: "H1", confidence: .medium, evidenceIDs: ["E1"])
        ],
        nextSteps: [
            .init(action: "add_logging", detail: "Add lifecycle logs", why: "Verify object lifetime", evidenceIDs: ["H1"])
        ],
        unknowns: ["dsym_missing"]
    )
    let data = try JSONEncoder().encode(report)
    let decoded = try JSONDecoder().decode(LLMReport.self, from: data)
    #expect(decoded.topHypotheses.count == 1)
    #expect(decoded.unknowns.contains("dsym_missing"))
}

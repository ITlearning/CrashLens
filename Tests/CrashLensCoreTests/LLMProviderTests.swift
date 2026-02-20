import Testing
import Foundation
@testable import CrashLensCore

private func sampleFacts() -> AnalysisFacts {
    AnalysisFacts(
        input: .init(crashFile: "crash.crash", generatedAt: "2026-02-14T12:00:00Z"),
        crash: .init(
            process: "MyApp",
            exceptionType: "EXC_BAD_ACCESS (SIGSEGV)",
            triggeredThread: 0
        ),
        evidence: [
            Evidence(id: "E1", type: .exception, text: "EXC_BAD_ACCESS"),
            Evidence(id: "F1", type: .frame, text: "0 MyApp 0x100abc", thread: 0, frameIndex: 0, module: "MyApp"),
        ],
        notes: .init(redacted: false, redactionRules: [])
    )
}

private func sampleHypotheses() -> HypothesisResult {
    HypothesisResult(hypotheses: [
        Hypothesis(id: "H1", category: .memory, title: "Use-after-free", score: 0.78,
                   evidenceIDs: ["E1", "F1"], deterministicRationale: "EXC_BAD_ACCESS"),
        Hypothesis(id: "H2", category: .concurrency, title: "Race condition", score: 0.3,
                   evidenceIDs: ["F1"], deterministicRationale: "App module in crash"),
    ])
}

@Test func mockProviderReturnsValidReport() async throws {
    let provider = MockProvider()
    let report = try await provider.generate(facts: sampleFacts(), hypotheses: sampleHypotheses(), rawText: "raw crash text")
    #expect(!report.summary.isEmpty)
    #expect(!report.topHypotheses.isEmpty)
    #expect(!report.nextSteps.isEmpty)
    #expect(!report.unknowns.isEmpty)
}

@Test func mockProviderEvidenceIDsAreValid() async throws {
    let facts = sampleFacts()
    let hypotheses = sampleHypotheses()
    let provider = MockProvider()
    let report = try await provider.generate(facts: facts, hypotheses: hypotheses, rawText: "raw crash text")
    let validEvidenceIDs = Set(facts.evidence.map(\.id))
    let validHypothesisIDs = Set(hypotheses.hypotheses.map(\.id))
    let allValidIDs = validEvidenceIDs.union(validHypothesisIDs)

    for rh in report.topHypotheses {
        #expect(validHypothesisIDs.contains(rh.hypothesisID),
                "Report references non-existent hypothesis \(rh.hypothesisID)")
        for eid in rh.evidenceIDs {
            #expect(allValidIDs.contains(eid),
                    "Report hypothesis references non-existent evidence \(eid)")
        }
    }
}

@Test func mockProviderUsesTopHypotheses() async throws {
    let provider = MockProvider()
    let report = try await provider.generate(facts: sampleFacts(), hypotheses: sampleHypotheses(), rawText: "raw crash text")
    // Should include at least the top hypothesis
    #expect(report.topHypotheses.contains { $0.hypothesisID == "H1" })
}

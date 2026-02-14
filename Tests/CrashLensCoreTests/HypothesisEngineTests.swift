import Testing
import Foundation
@testable import CrashLensCore

// MARK: - Helpers

private func makeFacts(
    exceptionType: String? = nil,
    terminationReason: String? = nil,
    triggeredThread: Int? = 0,
    extraEvidence: [Evidence] = []
) -> AnalysisFacts {
    var evidence: [Evidence] = []
    var counter = 1

    if let exType = exceptionType {
        evidence.append(Evidence(id: "E\(counter)", type: .exception, text: "Exception Type: \(exType)"))
        counter += 1
    }
    if let reason = terminationReason {
        evidence.append(Evidence(id: "E\(counter)", type: .terminationReason, text: "Termination Reason: \(reason)"))
        counter += 1
    }
    if let thread = triggeredThread {
        evidence.append(Evidence(id: "E\(counter)", type: .triggeredThread, text: "Triggered by Thread: \(thread)"))
        counter += 1
    }
    evidence.append(contentsOf: extraEvidence)

    return AnalysisFacts(
        input: .init(crashFile: "test.crash", generatedAt: "2026-02-14T00:00:00Z"),
        crash: .init(
            exceptionType: exceptionType,
            terminationReason: terminationReason,
            triggeredThread: triggeredThread
        ),
        evidence: evidence,
        notes: .init(redacted: false, redactionRules: [])
    )
}

// MARK: - Tests

@Test func excBadAccessProducesMemoryHypothesis() {
    let facts = makeFacts(exceptionType: "EXC_BAD_ACCESS (SIGSEGV)")
    let engine = HypothesisEngine()
    let result = engine.analyze(facts)
    let memoryH = result.hypotheses.first { $0.category == .memory }
    #expect(memoryH != nil)
    #expect(memoryH!.score >= 0.5)
}

@Test func sigabrtProducesAssertionHypothesis() {
    let facts = makeFacts(exceptionType: "EXC_CRASH (SIGABRT)")
    let engine = HypothesisEngine()
    let result = engine.analyze(facts)
    let assertionH = result.hypotheses.first { $0.category == .assertion }
    #expect(assertionH != nil)
    #expect(assertionH!.score >= 0.5)
}

@Test func watchdogTerminationProducesWatchdogHypothesis() {
    let facts = makeFacts(
        exceptionType: "EXC_CRASH (SIGKILL)",
        terminationReason: "Namespace SPRINGBOARD, Code 0x8badf00d"
    )
    let engine = HypothesisEngine()
    let result = engine.analyze(facts)
    let watchdogH = result.hypotheses.first { $0.category == .watchdog }
    #expect(watchdogH != nil)
    #expect(watchdogH!.score >= 0.6)
}

@Test func jetsamProducesOOMHypothesis() {
    let facts = makeFacts(
        exceptionType: "EXC_RESOURCE",
        terminationReason: "RESOURCE_LIMIT_EXCEEDED",
        extraEvidence: [
            Evidence(id: "L1", type: .memoryWarning, text: "didReceiveMemoryWarning", category: "memory")
        ]
    )
    let engine = HypothesisEngine()
    let result = engine.analyze(facts)
    let oomH = result.hypotheses.first { $0.category == .oom }
    #expect(oomH != nil)
}

@Test func reconnectPatternProducesNetworkHypothesis() {
    let facts = makeFacts(
        exceptionType: "EXC_BAD_ACCESS (SIGSEGV)",
        extraEvidence: [
            Evidence(id: "L1", type: .logEvent, text: "RTMP reconnect start", category: "stream"),
            Evidence(id: "L2", type: .logEvent, text: "RTMP reconnect start", category: "stream"),
            Evidence(id: "L3", type: .logEvent, text: "Connection timeout", category: "network"),
        ]
    )
    let engine = HypothesisEngine()
    let result = engine.analyze(facts)
    let networkH = result.hypotheses.first { $0.category == .network }
    #expect(networkH != nil)
}

@Test func hypothesesAreSortedByScore() {
    let facts = makeFacts(
        exceptionType: "EXC_BAD_ACCESS (SIGSEGV)",
        terminationReason: nil,
        extraEvidence: [
            Evidence(id: "L1", type: .logEvent, text: "reconnect start", category: "stream"),
            Evidence(id: "F1", type: .frame, text: "0 MyApp 0x123", thread: 0, frameIndex: 0, module: "MyApp"),
        ]
    )
    let engine = HypothesisEngine()
    let result = engine.analyze(facts)
    let scores = result.hypotheses.map(\.score)
    #expect(scores == scores.sorted(by: >))
}

@Test func evidenceIDsReferenceExistingEvidence() {
    let facts = makeFacts(exceptionType: "EXC_BAD_ACCESS (SIGSEGV)")
    let engine = HypothesisEngine()
    let result = engine.analyze(facts)
    let validIDs = Set(facts.evidence.map(\.id))
    for h in result.hypotheses {
        for eid in h.evidenceIDs {
            #expect(validIDs.contains(eid), "Hypothesis \(h.id) references non-existent evidence \(eid)")
        }
    }
}

@Test func hypothesesHaveUniqueIDs() {
    let facts = makeFacts(
        exceptionType: "EXC_BAD_ACCESS (SIGSEGV)",
        extraEvidence: [
            Evidence(id: "L1", type: .logEvent, text: "reconnect start", category: "stream"),
        ]
    )
    let engine = HypothesisEngine()
    let result = engine.analyze(facts)
    let ids = result.hypotheses.map(\.id)
    #expect(Set(ids).count == ids.count, "Hypothesis IDs should be unique")
}

@Test func atLeastOneHypothesisGenerated() {
    let facts = makeFacts(exceptionType: "EXC_BAD_ACCESS (SIGSEGV)")
    let engine = HypothesisEngine()
    let result = engine.analyze(facts)
    #expect(!result.hypotheses.isEmpty)
}

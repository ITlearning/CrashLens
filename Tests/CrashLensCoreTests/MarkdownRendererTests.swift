import Testing
import Foundation
@testable import CrashLensCore

private func sampleFacts() -> AnalysisFacts {
    AnalysisFacts(
        input: .init(crashFile: "crash_01.crash", logFile: "app_01.log", generatedAt: "2026-02-14T12:00:00Z"),
        crash: .init(
            process: "MyApp",
            bundleID: "com.example.myapp",
            appVersion: "1.2.3",
            osVersion: "iOS 17.4",
            device: "iPhone15,2",
            exceptionType: "EXC_BAD_ACCESS (SIGSEGV)",
            triggeredThread: 0
        ),
        evidence: [
            Evidence(id: "E1", type: .exception, text: "Exception Type: EXC_BAD_ACCESS (SIGSEGV)"),
            Evidence(id: "F1", type: .frame, text: "0 MyApp 0x100abc123", thread: 0, frameIndex: 0, module: "MyApp"),
            Evidence(id: "L1", type: .logEvent, text: "RTMP reconnect start", timestamp: "15:27:31", category: "stream"),
        ],
        notes: .init(redacted: false, redactionRules: [])
    )
}

private func sampleHypotheses() -> HypothesisResult {
    HypothesisResult(hypotheses: [
        Hypothesis(id: "H1", category: .memory, title: "Use-after-free", score: 0.78,
                   evidenceIDs: ["E1", "F1"], deterministicRationale: "EXC_BAD_ACCESS + app module in top frame"),
        Hypothesis(id: "H2", category: .network, title: "Reconnect storm", score: 0.3,
                   evidenceIDs: ["L1"], deterministicRationale: "Reconnect events before crash"),
    ])
}

@Test func markdownContainsCrashInfoSection() {
    let renderer = MarkdownRenderer()
    let md = renderer.render(facts: sampleFacts(), hypotheses: sampleHypotheses())
    #expect(md.contains("# CrashLens Report"))
    #expect(md.contains("## Crash Info"))
    #expect(md.contains("MyApp"))
    #expect(md.contains("EXC_BAD_ACCESS"))
}

@Test func markdownContainsEvidenceSection() {
    let renderer = MarkdownRenderer()
    let md = renderer.render(facts: sampleFacts(), hypotheses: sampleHypotheses())
    #expect(md.contains("## Evidence"))
    #expect(md.contains("E1"))
    #expect(md.contains("F1"))
    #expect(md.contains("L1"))
}

@Test func markdownContainsHypothesesSection() {
    let renderer = MarkdownRenderer()
    let md = renderer.render(facts: sampleFacts(), hypotheses: sampleHypotheses())
    #expect(md.contains("## Hypotheses"))
    #expect(md.contains("H1"))
    #expect(md.contains("0.78"))
    #expect(md.contains("Use-after-free"))
}

@Test func markdownContainsNextStepsSection() {
    let renderer = MarkdownRenderer()
    let md = renderer.render(facts: sampleFacts(), hypotheses: sampleHypotheses())
    #expect(md.contains("## Recommended Next Steps"))
}

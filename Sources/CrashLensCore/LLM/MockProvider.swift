import Foundation

public struct MockProvider: LLMProvider, Sendable {

    public init() {}

    public func generate(facts: AnalysisFacts, hypotheses: HypothesisResult, rawText _: String) async throws -> LLMReport {
        let topHypotheses = hypotheses.hypotheses.prefix(3).map { h in
            ReportHypothesis(
                hypothesisID: h.id,
                confidence: confidenceFromScore(h.score),
                evidenceIDs: h.evidenceIDs
            )
        }

        let nextSteps = hypotheses.hypotheses.prefix(3).map { h in
            NextStep(
                action: actionFor(h.category),
                detail: "Investigate \(h.title.lowercased()) based on evidence",
                why: h.deterministicRationale,
                evidenceIDs: [h.id]
            )
        }

        var unknowns: [String] = []
        if facts.crash.terminationReason == nil && facts.crash.exceptionType == nil {
            unknowns.append("Neither exception type nor termination reason found")
        }
        let frameCount = facts.evidence.filter { $0.type == .frame }.count
        if frameCount == 0 {
            unknowns.append("No stack frames available for analysis")
        }
        unknowns.append("dSYM not available; symbols may be incomplete")

        let summary = buildSummary(facts: facts, hypotheses: hypotheses)

        return LLMReport(
            summary: summary,
            topHypotheses: Array(topHypotheses),
            nextSteps: Array(nextSteps),
            unknowns: unknowns
        )
    }

    // MARK: - Private

    private func confidenceFromScore(_ score: Double) -> Confidence {
        switch score {
        case 0.7...: return .high
        case 0.4...: return .medium
        default: return .low
        }
    }

    private func actionFor(_ category: HypothesisCategory) -> String {
        switch category {
        case .memory: return "enable_asan"
        case .watchdog: return "profile_main_thread"
        case .oom: return "profile_memory"
        case .concurrency: return "enable_tsan"
        case .network: return "add_backoff"
        case .assertion: return "review_assertions"
        }
    }

    private func buildSummary(facts: AnalysisFacts, hypotheses: HypothesisResult) -> String {
        let process = facts.crash.process ?? "Unknown process"
        let exception = facts.crash.exceptionType ?? "Unknown exception"
        let topCategory = hypotheses.hypotheses.first?.category.rawValue ?? "unknown"
        return "\(process) crashed with \(exception). Primary hypothesis: \(topCategory)."
    }
}

import Foundation

public protocol LLMProvider: Sendable {
    func generate(facts: AnalysisFacts, hypotheses: HypothesisResult) async throws -> LLMReport
}

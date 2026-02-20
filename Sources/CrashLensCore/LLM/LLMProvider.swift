import Foundation

public protocol LLMProvider: Sendable {
    func generate(facts: AnalysisFacts, hypotheses: HypothesisResult, rawText: String) async throws -> LLMReport
}

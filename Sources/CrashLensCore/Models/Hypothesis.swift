import Foundation

public struct HypothesisResult: Codable, Sendable {
    public let version: String
    public var hypotheses: [Hypothesis]

    public init(version: String = "0.1", hypotheses: [Hypothesis]) {
        self.version = version
        self.hypotheses = hypotheses
    }
}

public struct Hypothesis: Codable, Sendable {
    public let id: String
    public let category: HypothesisCategory
    public let title: String
    public var score: Double
    public var evidenceIDs: [String]
    public let deterministicRationale: String

    public init(id: String, category: HypothesisCategory, title: String, score: Double,
                evidenceIDs: [String], deterministicRationale: String) {
        self.id = id
        self.category = category
        self.title = title
        self.score = score
        self.evidenceIDs = evidenceIDs
        self.deterministicRationale = deterministicRationale
    }
}

public enum HypothesisCategory: String, Codable, Sendable, CaseIterable {
    case memory
    case watchdog
    case oom
    case concurrency
    case network
    case assertion
}

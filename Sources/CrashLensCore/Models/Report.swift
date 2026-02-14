import Foundation

public struct LLMReport: Codable, Sendable {
    public let version: String
    public let summary: String
    public let topHypotheses: [ReportHypothesis]
    public let nextSteps: [NextStep]
    public let unknowns: [String]

    public init(version: String = "0.1", summary: String, topHypotheses: [ReportHypothesis],
                nextSteps: [NextStep], unknowns: [String]) {
        self.version = version
        self.summary = summary
        self.topHypotheses = topHypotheses
        self.nextSteps = nextSteps
        self.unknowns = unknowns
    }
}

public struct ReportHypothesis: Codable, Sendable {
    public let hypothesisID: String
    public let confidence: Confidence
    public let evidenceIDs: [String]

    public init(hypothesisID: String, confidence: Confidence, evidenceIDs: [String]) {
        self.hypothesisID = hypothesisID
        self.confidence = confidence
        self.evidenceIDs = evidenceIDs
    }
}

public enum Confidence: String, Codable, Sendable {
    case high, medium, low
}

public struct NextStep: Codable, Sendable {
    public let action: String
    public let detail: String
    public let why: String
    public let evidenceIDs: [String]

    public init(action: String, detail: String, why: String, evidenceIDs: [String]) {
        self.action = action
        self.detail = detail
        self.why = why
        self.evidenceIDs = evidenceIDs
    }
}

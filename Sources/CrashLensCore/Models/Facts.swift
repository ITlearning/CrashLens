import Foundation

public struct AnalysisFacts: Codable, Sendable {
    public let version: String
    public let input: InputInfo
    public let crash: CrashInfo
    public var evidence: [Evidence]
    public let notes: RedactionNotes

    public init(version: String = "0.1", input: InputInfo, crash: CrashInfo,
                evidence: [Evidence], notes: RedactionNotes) {
        self.version = version
        self.input = input
        self.crash = crash
        self.evidence = evidence
        self.notes = notes
    }
}

public struct InputInfo: Codable, Sendable {
    public let crashFile: String
    public let logFile: String?
    public let generatedAt: String

    public init(crashFile: String, logFile: String? = nil, generatedAt: String) {
        self.crashFile = crashFile
        self.logFile = logFile
        self.generatedAt = generatedAt
    }
}

public struct CrashInfo: Codable, Sendable {
    public let process: String?
    public let bundleID: String?
    public let appVersion: String?
    public let osVersion: String?
    public let device: String?
    public let exceptionType: String?
    public let terminationReason: String?
    public let triggeredThread: Int?

    public init(process: String? = nil, bundleID: String? = nil, appVersion: String? = nil,
                osVersion: String? = nil, device: String? = nil, exceptionType: String? = nil,
                terminationReason: String? = nil, triggeredThread: Int? = nil) {
        self.process = process
        self.bundleID = bundleID
        self.appVersion = appVersion
        self.osVersion = osVersion
        self.device = device
        self.exceptionType = exceptionType
        self.terminationReason = terminationReason
        self.triggeredThread = triggeredThread
    }
}

public struct RedactionNotes: Codable, Sendable {
    public let redacted: Bool
    public let redactionRules: [String]

    public init(redacted: Bool, redactionRules: [String]) {
        self.redacted = redacted
        self.redactionRules = redactionRules
    }
}

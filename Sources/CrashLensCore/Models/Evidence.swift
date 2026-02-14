import Foundation

public struct Evidence: Codable, Sendable, Equatable {
    public let id: String
    public let type: EvidenceType
    public let text: String
    public var thread: Int?
    public var frameIndex: Int?
    public var module: String?
    public var symbol: String?
    public var timestamp: String?
    public var category: String?

    public init(id: String, type: EvidenceType, text: String, thread: Int? = nil,
                frameIndex: Int? = nil, module: String? = nil, symbol: String? = nil,
                timestamp: String? = nil, category: String? = nil) {
        self.id = id
        self.type = type
        self.text = text
        self.thread = thread
        self.frameIndex = frameIndex
        self.module = module
        self.symbol = symbol
        self.timestamp = timestamp
        self.category = category
    }
}

public enum EvidenceType: String, Codable, Sendable {
    case exception = "exception_line"
    case triggeredThread = "triggered_thread"
    case frame = "frame"
    case logEvent = "log_event"
    case terminationReason = "termination_reason"
    case memoryWarning = "memory_warning"
}

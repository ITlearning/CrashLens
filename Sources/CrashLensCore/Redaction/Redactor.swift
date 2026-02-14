import Foundation

public struct Redactor: Sendable {

    public init() {}

    public struct RedactionResult: Sendable {
        public let evidence: [Evidence]
        public let notes: RedactionNotes
    }

    public func redact(_ evidence: [Evidence]) -> RedactionResult {
        var appliedRules: Set<String> = []
        var redactedEvidence: [Evidence] = []

        for item in evidence {
            var text = item.text
            var changed = false

            // File paths: /Users/username/...
            let filePathPattern = #"/Users/[^/\s]+/"#
            if let regex = try? NSRegularExpression(pattern: filePathPattern),
               regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil {
                text = regex.stringByReplacingMatches(
                    in: text,
                    range: NSRange(text.startIndex..., in: text),
                    withTemplate: "/Users/<redacted>/"
                )
                appliedRules.insert("file_paths")
                changed = true
            }

            // Email addresses
            let emailPattern = #"[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}"#
            if let regex = try? NSRegularExpression(pattern: emailPattern),
               regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil {
                text = regex.stringByReplacingMatches(
                    in: text,
                    range: NSRange(text.startIndex..., in: text),
                    withTemplate: "<redacted_email>"
                )
                appliedRules.insert("emails")
                changed = true
            }

            // Bearer tokens
            let bearerPattern = #"Bearer\s+\S+"#
            if let regex = try? NSRegularExpression(pattern: bearerPattern),
               regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil {
                text = regex.stringByReplacingMatches(
                    in: text,
                    range: NSRange(text.startIndex..., in: text),
                    withTemplate: "Bearer <redacted_secret>"
                )
                appliedRules.insert("tokens")
                changed = true
            }

            // API keys: api_key=..., apikey=..., secret=...
            let apiKeyPattern = #"(api_key|apikey|secret|token)=\S+"#
            if let regex = try? NSRegularExpression(pattern: apiKeyPattern, options: .caseInsensitive),
               regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil {
                text = regex.stringByReplacingMatches(
                    in: text,
                    range: NSRange(text.startIndex..., in: text),
                    withTemplate: "$1=<redacted_secret>"
                )
                appliedRules.insert("tokens")
                changed = true
            }

            // IP addresses (v4)
            let ipPattern = #"\b\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}\b"#
            if let regex = try? NSRegularExpression(pattern: ipPattern),
               regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil {
                // Avoid redacting hex addresses like 0x100000000
                // IP pattern won't match those since they have 0x prefix
                text = regex.stringByReplacingMatches(
                    in: text,
                    range: NSRange(text.startIndex..., in: text),
                    withTemplate: "<redacted_ip>"
                )
                appliedRules.insert("ip_addresses")
                changed = true
            }

            var redacted = item
            if changed {
                redacted = Evidence(
                    id: item.id,
                    type: item.type,
                    text: text,
                    thread: item.thread,
                    frameIndex: item.frameIndex,
                    module: item.module,
                    symbol: item.symbol,
                    timestamp: item.timestamp,
                    category: item.category
                )
            }
            redactedEvidence.append(redacted)
        }

        let notes = RedactionNotes(
            redacted: !appliedRules.isEmpty,
            redactionRules: appliedRules.sorted()
        )

        return RedactionResult(evidence: redactedEvidence, notes: notes)
    }
}

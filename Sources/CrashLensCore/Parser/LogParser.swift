import Foundation

public struct LogParser: Sendable {

    /// Categories considered relevant for crash analysis
    private static let relevantCategories: Set<String> = [
        "stream", "network", "memory", "error", "crash", "warning"
    ]

    public init() {}

    public func parse(_ content: String) -> [Evidence] {
        guard !content.isEmpty else { return [] }

        let lines = content.components(separatedBy: .newlines)
        var evidence: [Evidence] = []
        var counter = 1

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }

            guard let parsed = parseLine(trimmed) else { continue }
            guard Self.relevantCategories.contains(parsed.category) else { continue }

            evidence.append(Evidence(
                id: "L\(counter)",
                type: .logEvent,
                text: parsed.message,
                timestamp: parsed.time,
                category: parsed.category
            ))
            counter += 1
        }

        return evidence
    }

    // MARK: - Private

    private struct ParsedLine {
        let time: String
        let category: String
        let message: String
    }

    private func parseLine(_ line: String) -> ParsedLine? {
        // Format: "2026-02-14 15:27:30.222 [category] message text"
        // Time part: after the date space, extract HH:MM:SS.mmm
        // Category: text inside []

        guard let bracketOpen = line.firstIndex(of: "["),
              let bracketClose = line.firstIndex(of: "]"),
              bracketOpen < bracketClose else {
            return nil
        }

        let category = String(line[line.index(after: bracketOpen)..<bracketClose])
        let message = String(line[line.index(after: bracketClose)...])
            .trimmingCharacters(in: .whitespaces)

        // Extract time: look for HH:MM:SS.mmm pattern in the part before [
        let prefix = String(line[line.startIndex..<bracketOpen]).trimmingCharacters(in: .whitespaces)
        let time = extractTime(from: prefix)

        return ParsedLine(time: time, category: category, message: message)
    }

    private func extractTime(from prefix: String) -> String {
        // prefix is like "2026-02-14 15:27:30.222"
        // We want "15:27:30.222"
        let parts = prefix.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[1])
        }
        return prefix
    }
}

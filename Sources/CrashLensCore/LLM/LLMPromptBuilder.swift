import Foundation

public enum LLMError: Error, Sendable {
    case httpError(Int)
    case invalidResponse
}

public struct LLMPromptBuilder: Sendable {

    public static func build(
        facts: AnalysisFacts,
        hypotheses: HypothesisResult,
        rawText: String
    ) -> (system: String, user: String) {
        let hasStructuredData = !hypotheses.hypotheses.isEmpty || !facts.evidence.isEmpty

        let idRule = hasStructuredData
            ? "- Only use hypothesis IDs and evidence IDs that appear in the structured data above."
            : "- No structured IDs are available. Generate your own IDs: use H1, H2… for hypotheses and F1, F2… for stack frames you identify."

        let systemPrompt = """
        You are an iOS crash analyst. Analyze the provided crash log and return a JSON report.

        Output ONLY valid JSON matching this exact schema (no markdown, no explanation):
        {
          "version": "0.1",
          "summary": "<one sentence summary of the crash cause>",
          "topHypotheses": [
            {"hypothesisID": "<H* ID>", "confidence": "high|medium|low", "evidenceIDs": ["<E*, F*, or L* IDs>"]}
          ],
          "nextSteps": [
            {"action": "<short_action_name>", "detail": "<what to do>", "why": "<why this helps>", "evidenceIDs": ["<IDs>"]}
          ],
          "unknowns": ["<what information is missing or unclear>"]
        }

        Rules:
        \(idRule)
        - If raw crash text is incomplete, reason from what is available.
        - Always populate topHypotheses and nextSteps with at least one entry if possible.
        - Return valid JSON only. No markdown code blocks.
        """

        var lines: [String] = []

        if !hypotheses.hypotheses.isEmpty {
            lines.append("## Hypotheses")
            for h in hypotheses.hypotheses {
                lines.append("- \(h.id) [\(h.category.rawValue), score=\(String(format: "%.2f", h.score))]: \(h.title)")
            }
        }

        if !facts.evidence.isEmpty {
            lines.append("\n## Evidence")
            for e in facts.evidence {
                lines.append("- \(e.id) [\(e.type.rawValue)]: \(e.text)")
            }
        }

        lines.append("\n## Raw Crash Log")
        let truncated = rawText.count > 8000
            ? String(rawText.prefix(8000)) + "\n...(truncated)"
            : rawText
        lines.append(truncated)

        lines.append("\nReturn JSON report.")

        return (systemPrompt, lines.joined(separator: "\n"))
    }

    public static func parseReport(from text: String) throws -> LLMReport {
        var cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)

        // Strip markdown code fences if present
        if cleaned.hasPrefix("```") {
            let lines = cleaned.components(separatedBy: "\n")
            cleaned = lines.dropFirst().joined(separator: "\n")
            if cleaned.hasSuffix("```") {
                cleaned = String(cleaned.dropLast(3))
            }
        }
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)

        guard let data = cleaned.data(using: .utf8) else {
            throw LLMError.invalidResponse
        }
        return try JSONDecoder().decode(LLMReport.self, from: data)
    }
}

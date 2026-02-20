import Foundation

public struct ClaudeProvider: LLMProvider, Sendable {
    let apiKey: String
    let model: String

    public init(apiKey: String, model: String = "claude-sonnet-4-6") {
        self.apiKey = apiKey
        self.model = model
    }

    public func generate(
        facts: AnalysisFacts,
        hypotheses: HypothesisResult,
        rawText: String
    ) async throws -> LLMReport {
        let (systemPrompt, userMessage) = LLMPromptBuilder.build(
            facts: facts, hypotheses: hypotheses, rawText: rawText
        )

        let url = URL(string: "https://api.anthropic.com/v1/messages")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "max_tokens": 1024,
            "system": systemPrompt,
            "messages": [["role": "user", "content": userMessage]]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw LLMError.httpError((response as? HTTPURLResponse)?.statusCode ?? -1)
        }

        let parsed = try JSONDecoder().decode(ClaudeResponse.self, from: data)
        let text = parsed.content.first?.text ?? ""
        return try LLMPromptBuilder.parseReport(from: text)
    }
}

private struct ClaudeResponse: Decodable {
    let content: [ContentBlock]
    struct ContentBlock: Decodable {
        let type: String
        let text: String
    }
}

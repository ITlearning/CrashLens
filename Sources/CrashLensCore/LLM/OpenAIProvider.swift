import Foundation

public struct OpenAIProvider: LLMProvider, Sendable {
    let apiKey: String
    let model: String

    public init(apiKey: String, model: String = "gpt-4o") {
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

        let url = URL(string: "https://api.openai.com/v1/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userMessage]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw LLMError.httpError((response as? HTTPURLResponse)?.statusCode ?? -1)
        }

        let parsed = try JSONDecoder().decode(OpenAIResponse.self, from: data)
        let text = parsed.choices.first?.message.content ?? ""
        return try LLMPromptBuilder.parseReport(from: text)
    }
}

private struct OpenAIResponse: Decodable {
    let choices: [Choice]
    struct Choice: Decodable {
        let message: Message
    }
    struct Message: Decodable {
        let content: String
    }
}

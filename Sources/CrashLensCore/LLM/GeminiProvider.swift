import Foundation

public struct GeminiProvider: LLMProvider, Sendable {
    let apiKey: String
    let model: String

    public init(apiKey: String, model: String = "gemini-2.0-flash") {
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

        let urlString = "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent?key=\(apiKey)"
        let url = URL(string: urlString)!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "systemInstruction": [
                "parts": [["text": systemPrompt]]
            ],
            "contents": [
                ["role": "user", "parts": [["text": userMessage]]]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw LLMError.httpError((response as? HTTPURLResponse)?.statusCode ?? -1)
        }

        let parsed = try JSONDecoder().decode(GeminiResponse.self, from: data)
        let text = parsed.candidates.first?.content.parts.first?.text ?? ""
        return try LLMPromptBuilder.parseReport(from: text)
    }
}

private struct GeminiResponse: Decodable {
    let candidates: [Candidate]
    struct Candidate: Decodable {
        let content: Content
    }
    struct Content: Decodable {
        let parts: [Part]
    }
    struct Part: Decodable {
        let text: String
    }
}

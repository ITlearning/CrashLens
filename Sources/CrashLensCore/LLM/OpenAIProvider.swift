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

        // gpt-5.2-codex and reasoning models use the Responses API (/v1/responses)
        // older models (gpt-4o, gpt-4-turbo) use Chat Completions (/v1/chat/completions)
        let isResponsesModel = model.contains("codex") || model.hasPrefix("o1") || model.hasPrefix("o3")

        if isResponsesModel {
            return try await generateViaResponsesAPI(systemPrompt: systemPrompt, userMessage: userMessage)
        } else {
            return try await generateViaChatCompletions(systemPrompt: systemPrompt, userMessage: userMessage)
        }
    }

    // MARK: - Responses API (gpt-5.2-codex, o1, o3)

    private func generateViaResponsesAPI(systemPrompt: String, userMessage: String) async throws -> LLMReport {
        let url = URL(string: "https://api.openai.com/v1/responses")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "instructions": systemPrompt,
            "input": userMessage,
            "max_output_tokens": 1024
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw LLMError.httpError((response as? HTTPURLResponse)?.statusCode ?? -1)
        }

        let parsed = try JSONDecoder().decode(ResponsesAPIResponse.self, from: data)
        let text = parsed.output
            .first(where: { $0.type == "message" })?
            .content?
            .first?
            .text ?? ""
        return try LLMPromptBuilder.parseReport(from: text)
    }

    // MARK: - Chat Completions API (gpt-4o, gpt-4-turbo, etc.)

    private func generateViaChatCompletions(systemPrompt: String, userMessage: String) async throws -> LLMReport {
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

        let parsed = try JSONDecoder().decode(ChatCompletionsResponse.self, from: data)
        let text = parsed.choices.first?.message.content ?? ""
        return try LLMPromptBuilder.parseReport(from: text)
    }
}

// MARK: - Response models

private struct ResponsesAPIResponse: Decodable {
    let output: [OutputItem]

    struct OutputItem: Decodable {
        let type: String
        let content: [ContentItem]?

        struct ContentItem: Decodable {
            let text: String
        }
    }
}

private struct ChatCompletionsResponse: Decodable {
    let choices: [Choice]
    struct Choice: Decodable {
        let message: Message
    }
    struct Message: Decodable {
        let content: String
    }
}

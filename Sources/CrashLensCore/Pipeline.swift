import Foundation

public struct PipelineResult: Sendable {
    public let facts: AnalysisFacts
    public let hypotheses: HypothesisResult
    public let report: LLMReport?
    public let markdown: String
}

public struct Pipeline: Sendable {
    public let llmProvider: (any LLMProvider)?
    public let redact: Bool

    public init(llmProvider: (any LLMProvider)? = nil, redact: Bool = true) {
        self.llmProvider = llmProvider
        self.redact = redact
    }

    public func run(crashPath: String, logPath: String?, outputDir: String) async throws -> PipelineResult {
        let crashContent = try String(contentsOfFile: crashPath, encoding: .utf8)
        let fileName = URL(fileURLWithPath: crashPath).lastPathComponent
        return try await run(crashContent: crashContent, crashFileName: fileName, logPath: logPath, outputDir: outputDir)
    }

    public func run(crashContent: String, crashFileName: String = "<stdin>", logPath: String?, outputDir: String) async throws -> PipelineResult {

        // 2. Parse crash
        let crashParser = CrashParser()
        let parsedCrash = try crashParser.parse(crashContent)


        // 3. Parse logs (if provided)
        var logEvidence: [Evidence] = []
        var logContent: String = ""
        if let logPath, FileManager.default.fileExists(atPath: logPath) {
            logContent = try String(contentsOfFile: logPath, encoding: .utf8)
            let logParser = LogParser()
            logEvidence = logParser.parse(logContent)
        }

        // 4. Combine raw text for LLM
        let rawText = logContent.isEmpty ? crashContent : crashContent + "\n\n--- App Log ---\n" + logContent

        // 5. Merge evidence
        var allEvidence = parsedCrash.evidence + logEvidence

        // 6. Redact if enabled
        var notes = RedactionNotes(redacted: false, redactionRules: [])
        if redact {
            let redactor = Redactor()
            let redactionResult = redactor.redact(allEvidence)
            allEvidence = redactionResult.evidence
            notes = redactionResult.notes
        }

        // 7. Build facts
        let now = ISO8601DateFormatter().string(from: Date())
        let facts = AnalysisFacts(
            input: InputInfo(
                crashFile: crashFileName,
                logFile: logPath.map { URL(fileURLWithPath: $0).lastPathComponent },
                generatedAt: now
            ),
            crash: parsedCrash.crash,
            evidence: allEvidence,
            notes: notes
        )

        // 8. Run hypothesis engine
        let engine = HypothesisEngine()
        let hypotheses = engine.analyze(facts)

        // 9. Render markdown (always)
        let renderer = MarkdownRenderer()
        let markdown = renderer.render(facts: facts, hypotheses: hypotheses)

        // 10. LLM report (optional)
        var llmReport: LLMReport? = nil
        if let provider = llmProvider {
            do {
                llmReport = try await provider.generate(facts: facts, hypotheses: hypotheses, rawText: rawText)
            } catch {
                // Fallback: LLM failed, continue without report.json
                llmReport = nil
            }
        }

        // 11. Write outputs
        let outputURL = URL(fileURLWithPath: outputDir)
        try FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        let factsData = try encoder.encode(facts)
        try factsData.write(to: outputURL.appendingPathComponent("facts.json"))

        let hypothesesData = try encoder.encode(hypotheses)
        try hypothesesData.write(to: outputURL.appendingPathComponent("hypotheses.json"))

        try markdown.write(to: outputURL.appendingPathComponent("report.md"),
                           atomically: true, encoding: .utf8)

        if let report = llmReport {
            let reportData = try encoder.encode(report)
            try reportData.write(to: outputURL.appendingPathComponent("report.json"))
        }

        return PipelineResult(
            facts: facts,
            hypotheses: hypotheses,
            report: llmReport,
            markdown: markdown
        )
    }
}

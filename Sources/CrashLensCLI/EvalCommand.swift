import ArgumentParser
import CrashLensCore
import Foundation

struct EvalCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "eval",
        abstract: "Run regression tests against a golden set."
    )

    @Option(name: .long, help: "Path to golden set directory")
    var suite: String

    @Option(name: .long, help: "LLM mode for eval: mock (default)")
    var llm: String = "mock"

    func run() async throws {
        guard FileManager.default.fileExists(atPath: suite) else {
            throw ValidationError("Golden set directory not found: \(suite)")
        }

        let provider: (any LLMProvider)?
        switch llm.lowercased() {
        case "none":
            provider = nil
        case "mock":
            provider = MockProvider()
        default:
            throw ValidationError("Unknown LLM mode: \(llm). Use 'none' or 'mock'.")
        }

        let fm = FileManager.default
        let suiteURL = URL(fileURLWithPath: suite)
        let contents = try fm.contentsOfDirectory(at: suiteURL, includingPropertiesForKeys: [.isDirectoryKey])
        let caseDirs = contents.filter { url in
            (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
        }.sorted { $0.lastPathComponent < $1.lastPathComponent }

        guard !caseDirs.isEmpty else {
            print("No test cases found in \(suite)")
            throw ExitCode.failure
        }

        print("CrashLens Eval v\(CrashLensCore.version)")
        print("Suite: \(suite)")
        print("Cases: \(caseDirs.count)")
        print("---")

        var passed = 0
        var failed = 0

        for caseDir in caseDirs {
            let caseName = caseDir.lastPathComponent
            let crashPath = caseDir.appendingPathComponent("input.crash").path
            let logPath = caseDir.appendingPathComponent("input.log").path
            let logExists = fm.fileExists(atPath: logPath)

            guard fm.fileExists(atPath: crashPath) else {
                print("SKIP \(caseName): input.crash not found")
                continue
            }

            let outputDir = fm.temporaryDirectory
                .appendingPathComponent("crashlens-eval-\(caseName)-\(UUID().uuidString)")
            try fm.createDirectory(at: outputDir, withIntermediateDirectories: true)
            defer { try? fm.removeItem(at: outputDir) }

            do {
                let pipeline = Pipeline(llmProvider: provider, redact: false)
                let result = try await pipeline.run(
                    crashPath: crashPath,
                    logPath: logExists ? logPath : nil,
                    outputDir: outputDir.path
                )

                var errors: [String] = []

                // Check facts
                if result.facts.crash.exceptionType == nil && result.facts.crash.terminationReason == nil {
                    errors.append("No exception type or termination reason extracted")
                }
                if result.facts.evidence.isEmpty {
                    errors.append("No evidence extracted")
                }
                let frameCount = result.facts.evidence.filter { $0.type == .frame }.count
                if frameCount == 0 {
                    errors.append("No stack frames extracted")
                }

                // Check hypotheses
                if result.hypotheses.hypotheses.isEmpty {
                    errors.append("No hypotheses generated")
                }
                for h in result.hypotheses.hypotheses {
                    if h.score < 0 || h.score > 1 {
                        errors.append("Hypothesis \(h.id) score out of range: \(h.score)")
                    }
                    let validIDs = Set(result.facts.evidence.map(\.id))
                    for eid in h.evidenceIDs {
                        if !validIDs.contains(eid) {
                            errors.append("Hypothesis \(h.id) references invalid evidence: \(eid)")
                        }
                    }
                }

                // Check outputs exist
                if !fm.fileExists(atPath: outputDir.appendingPathComponent("facts.json").path) {
                    errors.append("facts.json not generated")
                }
                if !fm.fileExists(atPath: outputDir.appendingPathComponent("report.md").path) {
                    errors.append("report.md not generated")
                }

                // Validate JSON roundtrip
                let factsData = try Data(contentsOf: outputDir.appendingPathComponent("facts.json"))
                _ = try JSONDecoder().decode(AnalysisFacts.self, from: factsData)

                let hypData = try Data(contentsOf: outputDir.appendingPathComponent("hypotheses.json"))
                _ = try JSONDecoder().decode(HypothesisResult.self, from: hypData)

                if errors.isEmpty {
                    print("PASS \(caseName)")
                    passed += 1
                } else {
                    print("FAIL \(caseName):")
                    for e in errors {
                        print("  - \(e)")
                    }
                    failed += 1
                }
            } catch {
                print("FAIL \(caseName): \(error)")
                failed += 1
            }
        }

        print("---")
        print("Results: \(passed) passed, \(failed) failed, \(caseDirs.count) total")

        if failed > 0 {
            throw ExitCode.failure
        }
    }
}

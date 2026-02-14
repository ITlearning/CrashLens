import Foundation

public struct HypothesisEngine: Sendable {

    public init() {}

    public func analyze(_ facts: AnalysisFacts) -> HypothesisResult {
        var scores: [HypothesisCategory: CategoryAccumulator] = [:]

        // Initialize all categories
        for category in HypothesisCategory.allCases {
            scores[category] = CategoryAccumulator()
        }

        let exType = facts.crash.exceptionType?.uppercased() ?? ""
        let termReason = facts.crash.terminationReason?.uppercased() ?? ""

        // --- Exception type rules ---

        // EXC_BAD_ACCESS / SIGSEGV -> memory
        if exType.contains("EXC_BAD_ACCESS") || exType.contains("SIGSEGV") {
            scores[.memory]?.add(score: 0.6, evidenceIDs: evidenceIDs(for: .exception, in: facts),
                                 rationale: "EXC_BAD_ACCESS/SIGSEGV indicates invalid memory access")
        }

        // KERN_INVALID_ADDRESS in subtype
        let subtypeEvidence = facts.evidence.filter { $0.type == .exception && $0.text.uppercased().contains("KERN_INVALID_ADDRESS") }
        if !subtypeEvidence.isEmpty {
            scores[.memory]?.add(score: 0.2, evidenceIDs: subtypeEvidence.map(\.id),
                                 rationale: "KERN_INVALID_ADDRESS suggests use-after-free or null pointer")
        }

        // SIGABRT -> assertion
        if exType.contains("SIGABRT") {
            scores[.assertion]?.add(score: 0.7, evidenceIDs: evidenceIDs(for: .exception, in: facts),
                                    rationale: "SIGABRT typically indicates assertion failure or fatalError")
        }

        // --- Termination reason rules ---

        // 0x8badf00d -> watchdog
        if termReason.contains("8BADF00D") {
            scores[.watchdog]?.add(score: 0.7, evidenceIDs: evidenceIDs(for: .terminationReason, in: facts),
                                   rationale: "0x8badf00d indicates watchdog timeout (main thread blocked)")
        }

        // Jetsam / resource limit -> OOM
        if termReason.contains("JETSAM") || termReason.contains("RESOURCE_LIMIT") {
            scores[.oom]?.add(score: 0.6, evidenceIDs: evidenceIDs(for: .terminationReason, in: facts),
                              rationale: "Jetsam/resource limit termination indicates out-of-memory")
        }

        // --- Log event rules ---

        // Memory warnings -> OOM
        let memoryWarnings = facts.evidence.filter {
            $0.type == .memoryWarning ||
            ($0.type == .logEvent && $0.text.lowercased().contains("memorywarning"))
        }
        if !memoryWarnings.isEmpty {
            scores[.oom]?.add(score: 0.3, evidenceIDs: memoryWarnings.map(\.id),
                              rationale: "Memory warning events before crash suggest memory pressure")
        }

        // Reconnect/retry patterns -> network + concurrency
        let reconnectEvents = facts.evidence.filter {
            $0.type == .logEvent && (
                $0.text.lowercased().contains("reconnect") ||
                $0.text.lowercased().contains("retry")
            )
        }
        if !reconnectEvents.isEmpty {
            scores[.network]?.add(score: 0.3, evidenceIDs: reconnectEvents.map(\.id),
                                  rationale: "Reconnect/retry events indicate network instability before crash")
            scores[.concurrency]?.add(score: 0.2, evidenceIDs: reconnectEvents.map(\.id),
                                      rationale: "Reconnect during active processing may cause race conditions")
        }

        // Connection timeout -> network
        let timeoutEvents = facts.evidence.filter {
            $0.type == .logEvent && $0.text.lowercased().contains("timeout")
        }
        if !timeoutEvents.isEmpty {
            scores[.network]?.add(score: 0.2, evidenceIDs: timeoutEvents.map(\.id),
                                  rationale: "Connection timeouts suggest network issues")
        }

        // --- Frame rules ---

        // App module in top frame -> boost relevant category
        let topFrame = facts.evidence.first { $0.type == .frame && $0.frameIndex == 0 }
        if let frame = topFrame, let module = frame.module {
            let isSystemModule = ["UIKitCore", "CoreFoundation", "libswiftCore", "libsystem",
                                  "GraphicsServices", "libdyld", "CFNetwork", "Foundation"]
                .contains(where: { module.hasPrefix($0) })
            if !isSystemModule {
                // Boost the top-scoring category since crash is in app code
                if let topCategory = scores.max(by: { $0.value.totalScore < $1.value.totalScore })?.key,
                   scores[topCategory]!.totalScore > 0 {
                    scores[topCategory]?.add(score: 0.1, evidenceIDs: [frame.id],
                                             rationale: "Crash in app module (\(module)) increases confidence")
                }
            }
        }

        // --- Build hypotheses ---

        var hypotheses: [Hypothesis] = []
        var counter = 1

        let sortedCategories = scores
            .filter { $0.value.totalScore > 0 }
            .sorted { $0.value.totalScore > $1.value.totalScore }

        for (category, accumulator) in sortedCategories {
            hypotheses.append(Hypothesis(
                id: "H\(counter)",
                category: category,
                title: titleFor(category),
                score: min(accumulator.totalScore, 1.0),
                evidenceIDs: Array(Set(accumulator.evidenceIDs)),
                deterministicRationale: accumulator.rationales.joined(separator: "; ")
            ))
            counter += 1
        }

        return HypothesisResult(hypotheses: hypotheses)
    }

    // MARK: - Private

    private func evidenceIDs(for type: EvidenceType, in facts: AnalysisFacts) -> [String] {
        facts.evidence.filter { $0.type == type }.map(\.id)
    }

    private func titleFor(_ category: HypothesisCategory) -> String {
        switch category {
        case .memory: return "Invalid memory access (use-after-free, null pointer, or dangling reference)"
        case .watchdog: return "Main thread blocked / watchdog timeout"
        case .oom: return "Out of memory (excessive allocation or leak)"
        case .concurrency: return "Thread safety / race condition"
        case .network: return "Network instability (reconnect storm, timeout)"
        case .assertion: return "Assertion failure / fatalError / precondition"
        }
    }
}

private struct CategoryAccumulator {
    var totalScore: Double = 0
    var evidenceIDs: [String] = []
    var rationales: [String] = []

    mutating func add(score: Double, evidenceIDs: [String], rationale: String) {
        totalScore += score
        self.evidenceIDs.append(contentsOf: evidenceIDs)
        rationales.append(rationale)
    }
}

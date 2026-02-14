import Foundation

public struct CrashParser: Sendable {

    public init() {}

    public func parse(_ content: String) throws -> ParsedCrash {
        let lines = content.components(separatedBy: .newlines)

        let process = extractValue(from: lines, key: "Process")
            .flatMap { extractProcessName($0) }
        let bundleID = extractValue(from: lines, key: "Identifier")
        let appVersion = extractValue(from: lines, key: "Version")
        let osVersion = extractValue(from: lines, key: "OS Version")
        let device = extractValue(from: lines, key: "Hardware Model")
        let exceptionType = extractValue(from: lines, key: "Exception Type")
        let exceptionSubtype = extractValue(from: lines, key: "Exception Subtype")
        let terminationReason = extractValue(from: lines, key: "Termination Reason")
        let triggeredThread = extractTriggeredThread(from: lines)

        var evidence: [Evidence] = []
        var evidenceCounter = 1

        // Exception evidence
        if let exType = exceptionType {
            evidence.append(Evidence(
                id: "E\(evidenceCounter)",
                type: .exception,
                text: "Exception Type: \(exType)"
            ))
            evidenceCounter += 1
        }

        if let subtype = exceptionSubtype {
            evidence.append(Evidence(
                id: "E\(evidenceCounter)",
                type: .exception,
                text: "Exception Subtype: \(subtype)"
            ))
            evidenceCounter += 1
        }

        // Triggered thread evidence
        if let thread = triggeredThread {
            evidence.append(Evidence(
                id: "E\(evidenceCounter)",
                type: .triggeredThread,
                text: "Triggered by Thread: \(thread)"
            ))
            evidenceCounter += 1
        }

        // Termination reason evidence
        if let reason = terminationReason {
            evidence.append(Evidence(
                id: "E\(evidenceCounter)",
                type: .terminationReason,
                text: "Termination Reason: \(reason)"
            ))
            evidenceCounter += 1
        }

        // Parse crashed thread frames
        let crashedThreadIndex = triggeredThread ?? 0
        let frames = parseCrashedThreadFrames(from: lines, threadIndex: crashedThreadIndex)
        var frameCounter = 1
        for frame in frames.prefix(10) {
            evidence.append(Evidence(
                id: "F\(frameCounter)",
                type: .frame,
                text: frame.raw,
                thread: crashedThreadIndex,
                frameIndex: frame.index,
                module: frame.module
            ))
            frameCounter += 1
        }

        let crashInfo = CrashInfo(
            process: process,
            bundleID: bundleID,
            appVersion: appVersion,
            osVersion: osVersion,
            device: device,
            exceptionType: exceptionType,
            terminationReason: terminationReason,
            triggeredThread: triggeredThread
        )

        return ParsedCrash(crash: crashInfo, evidence: evidence)
    }

    // MARK: - Private

    private func extractValue(from lines: [String], key: String) -> String? {
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("\(key):") {
                let value = trimmed
                    .dropFirst(key.count + 1)
                    .trimmingCharacters(in: .whitespaces)
                return value.isEmpty ? nil : value
            }
        }
        return nil
    }

    private func extractProcessName(_ raw: String) -> String {
        // "MyApp [1234]" -> "MyApp"
        if let bracketRange = raw.range(of: " [") {
            return String(raw[raw.startIndex..<bracketRange.lowerBound])
        }
        return raw
    }

    private func extractTriggeredThread(from lines: [String]) -> Int? {
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("Triggered by Thread:") {
                let value = trimmed
                    .dropFirst("Triggered by Thread:".count)
                    .trimmingCharacters(in: .whitespaces)
                return Int(value)
            }
        }
        return nil
    }

    private func parseCrashedThreadFrames(from lines: [String], threadIndex: Int) -> [FrameInfo] {
        // Find the crashed thread section
        let crashedPattern = "Thread \(threadIndex) Crashed:"
        let crashedNamePattern = "Thread \(threadIndex) name:"

        var inCrashedThread = false
        var foundCrashedHeader = false
        var frames: [FrameInfo] = []

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.contains(crashedPattern) {
                inCrashedThread = true
                foundCrashedHeader = true
                continue
            }

            // Handle "Thread N name: ...\nThread N Crashed:" pattern
            if !foundCrashedHeader && trimmed.hasPrefix(crashedNamePattern) {
                // Next line might be "Thread N Crashed:"
                continue
            }

            if inCrashedThread {
                // Empty line or new thread section ends current thread
                if trimmed.isEmpty || trimmed.hasPrefix("Thread ") {
                    break
                }

                if let frame = parseFrameLine(trimmed) {
                    frames.append(frame)
                }
            }
        }

        return frames
    }

    private func parseFrameLine(_ line: String) -> FrameInfo? {
        // Format: "0   MyApp   0x0000000100abc123 0x100000000 + 11256099"
        // Or:     "0   MyApp   0x0000000100abc123 symbolName + 123"
        let parts = line.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count >= 4,
              let index = Int(parts[0]) else {
            return nil
        }

        let module = String(parts[1])
        let raw = line

        return FrameInfo(index: index, module: module, raw: raw)
    }
}

public struct ParsedCrash: Sendable {
    public let crash: CrashInfo
    public let evidence: [Evidence]
}

struct FrameInfo {
    let index: Int
    let module: String
    let raw: String
}

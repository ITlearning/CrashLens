import Testing
import Foundation
@testable import CrashLensCore

@Test func parseLogEvents() throws {
    let log = """
    2026-02-14 15:25:01.123 [info] Application launched
    2026-02-14 15:27:30.222 [network] Connection timeout after 30s
    2026-02-14 15:27:31.333 [stream] RTMP reconnect start
    2026-02-14 15:29:50.888 [memory] didReceiveMemoryWarning
    2026-02-14 15:30:44.200 [error] Decoder.handlePacket: unexpected nil buffer
    """
    let parser = LogParser()
    let evidence = parser.parse(log)
    // info is filtered out, only relevant categories kept
    #expect(evidence.count == 4)
    #expect(evidence.allSatisfy { $0.type == .logEvent })
}

@Test func logEvidenceHasIDs() throws {
    let log = """
    2026-02-14 15:27:30.222 [network] Connection timeout
    2026-02-14 15:27:31.333 [stream] RTMP reconnect start
    """
    let parser = LogParser()
    let evidence = parser.parse(log)
    #expect(evidence[0].id == "L1")
    #expect(evidence[1].id == "L2")
}

@Test func logEvidenceHasTimestamp() throws {
    let log = "2026-02-14 15:27:30.222 [network] Connection timeout"
    let parser = LogParser()
    let evidence = parser.parse(log)
    #expect(evidence[0].timestamp == "15:27:30.222")
}

@Test func logEvidenceHasCategory() throws {
    let log = "2026-02-14 15:27:31.333 [stream] RTMP reconnect start"
    let parser = LogParser()
    let evidence = parser.parse(log)
    #expect(evidence[0].category == "stream")
}

@Test func emptyLogReturnsEmptyEvidence() throws {
    let parser = LogParser()
    let evidence = parser.parse("")
    #expect(evidence.isEmpty)
}

@Test func filtersOutInfoCategory() throws {
    let log = """
    2026-02-14 15:25:01.123 [info] Application launched
    2026-02-14 15:25:02.456 [debug] Some debug output
    2026-02-14 15:27:30.222 [network] Connection timeout
    """
    let parser = LogParser()
    let evidence = parser.parse(log)
    #expect(evidence.count == 1)
    #expect(evidence[0].category == "network")
}

@Test func parseSampleLogFile() throws {
    let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("samples/app_01.log")
    let content = try String(contentsOf: url, encoding: .utf8)
    let parser = LogParser()
    let evidence = parser.parse(content)
    #expect(evidence.count >= 5)
    let categories = Set(evidence.compactMap(\.category))
    #expect(categories.contains("stream"))
    #expect(categories.contains("network"))
    #expect(categories.contains("memory"))
}

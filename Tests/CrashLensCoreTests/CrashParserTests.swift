import Testing
import Foundation
@testable import CrashLensCore

@Test func parseExceptionType() throws {
    let crash = """
    Exception Type:  EXC_BAD_ACCESS (SIGSEGV)
    Exception Subtype: KERN_INVALID_ADDRESS at 0x0000000000000010
    """
    let parser = CrashParser()
    let result = try parser.parse(crash)
    #expect(result.crash.exceptionType == "EXC_BAD_ACCESS (SIGSEGV)")
}

@Test func parseTriggeredThread() throws {
    let crash = """
    Exception Type:  EXC_BAD_ACCESS (SIGSEGV)
    Triggered by Thread:  3
    """
    let parser = CrashParser()
    let result = try parser.parse(crash)
    #expect(result.crash.triggeredThread == 3)
}

@Test func parseProcessInfo() throws {
    let crash = """
    Process:             MyApp [1234]
    Path:                /private/var/containers/Bundle/Application/.../MyApp.app/MyApp
    Identifier:          com.example.myapp
    Version:             1.2.3 (100)
    OS Version:          iPhone OS 17.4 (21E219)
    Hardware Model:      iPhone15,2
    """
    let parser = CrashParser()
    let result = try parser.parse(crash)
    #expect(result.crash.process == "MyApp")
    #expect(result.crash.bundleID == "com.example.myapp")
    #expect(result.crash.appVersion == "1.2.3 (100)")
    #expect(result.crash.osVersion == "iPhone OS 17.4 (21E219)")
    #expect(result.crash.device == "iPhone15,2")
}

@Test func parseThreadFrames() throws {
    let crash = """
    Exception Type:  EXC_BAD_ACCESS (SIGSEGV)
    Triggered by Thread:  0

    Thread 0 Crashed:
    0   MyApp                   0x0000000100abc123 0x100000000 + 11256099
    1   MyApp                   0x0000000100abd456 0x100000000 + 11260000
    2   UIKitCore               0x00000001a2345678 0x1a2000000 + 3430008
    """
    let parser = CrashParser()
    let result = try parser.parse(crash)
    let frames = result.evidence.filter { $0.type == .frame }
    #expect(frames.count >= 2)
    #expect(frames[0].module == "MyApp")
    #expect(frames[0].thread == 0)
    #expect(frames[0].frameIndex == 0)
}

@Test func parseTerminationReason() throws {
    let crash = """
    Exception Type:  EXC_CRASH (SIGKILL)
    Termination Reason: Namespace SPRINGBOARD, Code 0x8badf00d
    """
    let parser = CrashParser()
    let result = try parser.parse(crash)
    #expect(result.crash.terminationReason?.contains("8badf00d") == true)
}

@Test func exceptionEvidence() throws {
    let crash = """
    Exception Type:  EXC_BAD_ACCESS (SIGSEGV)
    Exception Subtype: KERN_INVALID_ADDRESS at 0x0000000000000010
    Triggered by Thread:  0
    """
    let parser = CrashParser()
    let result = try parser.parse(crash)
    let exceptions = result.evidence.filter { $0.type == .exception }
    #expect(!exceptions.isEmpty)
    #expect(exceptions[0].text.contains("EXC_BAD_ACCESS"))
}

@Test func triggeredThreadEvidence() throws {
    let crash = """
    Exception Type:  EXC_BAD_ACCESS (SIGSEGV)
    Triggered by Thread:  2
    """
    let parser = CrashParser()
    let result = try parser.parse(crash)
    let threadEvidence = result.evidence.filter { $0.type == .triggeredThread }
    #expect(!threadEvidence.isEmpty)
}

@Test func parseSampleFile() throws {
    let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("samples/crash_01.crash")
    let content = try String(contentsOf: url, encoding: .utf8)
    let parser = CrashParser()
    let result = try parser.parse(content)
    #expect(result.crash.process == "MyStreamApp")
    #expect(result.crash.bundleID == "com.example.mystreamapp")
    #expect(result.crash.appVersion == "2.5.1 (142)")
    #expect(result.crash.osVersion == "iPhone OS 17.4 (21E219)")
    #expect(result.crash.device == "iPhone15,2")
    #expect(result.crash.exceptionType == "EXC_BAD_ACCESS (SIGSEGV)")
    #expect(result.crash.triggeredThread == 0)
    let frames = result.evidence.filter { $0.type == .frame }
    #expect(frames.count >= 3)
    #expect(frames[0].module == "MyStreamApp")
}

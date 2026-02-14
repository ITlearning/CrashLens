import Testing
@testable import CrashLensCore

@Test func versionExists() {
    #expect(!CrashLensCore.version.isEmpty)
}

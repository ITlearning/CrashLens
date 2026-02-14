import Testing
import Foundation
@testable import CrashLensCore

@Test func redactsFilePaths() {
    let evidence = [Evidence(id: "E1", type: .exception, text: "Path: /Users/tabber/Projects/MyApp/Source.swift")]
    let redactor = Redactor()
    let result = redactor.redact(evidence)
    #expect(result.evidence[0].text.contains("<redacted>"))
    #expect(!result.evidence[0].text.contains("tabber"))
}

@Test func redactsEmailAddresses() {
    let evidence = [Evidence(id: "E1", type: .logEvent, text: "User: john@example.com logged in")]
    let redactor = Redactor()
    let result = redactor.redact(evidence)
    #expect(result.evidence[0].text.contains("<redacted_email>"))
    #expect(!result.evidence[0].text.contains("john@example.com"))
}

@Test func redactsSecrets() {
    let evidence = [
        Evidence(id: "E1", type: .logEvent, text: "Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.token"),
        Evidence(id: "E2", type: .logEvent, text: "api_key=sk-1234567890abcdef"),
    ]
    let redactor = Redactor()
    let result = redactor.redact(evidence)
    #expect(result.evidence[0].text.contains("<redacted_secret>"))
    #expect(result.evidence[1].text.contains("<redacted_secret>"))
}

@Test func redactsIPAddresses() {
    let evidence = [Evidence(id: "E1", type: .logEvent, text: "Connected to 192.168.1.100:8080")]
    let redactor = Redactor()
    let result = redactor.redact(evidence)
    #expect(result.evidence[0].text.contains("<redacted_ip>"))
    #expect(!result.evidence[0].text.contains("192.168.1.100"))
}

@Test func leavesNonSensitiveTextUnchanged() {
    let evidence = [Evidence(id: "F1", type: .frame, text: "0   MyApp   0x0000000100abc123 0x100000000 + 11256099")]
    let redactor = Redactor()
    let result = redactor.redact(evidence)
    #expect(result.evidence[0].text == evidence[0].text)
}

@Test func redactionNotesReflectAppliedRules() {
    let evidence = [
        Evidence(id: "E1", type: .logEvent, text: "User: john@example.com at /Users/tabber/path")
    ]
    let redactor = Redactor()
    let result = redactor.redact(evidence)
    #expect(result.notes.redacted)
    #expect(!result.notes.redactionRules.isEmpty)
}

@Test func noRedactionWhenNothingSensitive() {
    let evidence = [Evidence(id: "F1", type: .frame, text: "0   MyApp   0x0000000100abc123")]
    let redactor = Redactor()
    let result = redactor.redact(evidence)
    #expect(!result.notes.redacted)
    #expect(result.notes.redactionRules.isEmpty)
}

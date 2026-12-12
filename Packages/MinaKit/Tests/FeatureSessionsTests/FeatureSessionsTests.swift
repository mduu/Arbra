import Testing

@testable import FeatureSessions

@Test func moduleIsLinked() {
    #expect(FeatureSessions.name == "FeatureSessions")
}

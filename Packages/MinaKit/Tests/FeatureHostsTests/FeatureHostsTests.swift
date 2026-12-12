import Testing

@testable import FeatureHosts

@Test func moduleIsLinked() {
    #expect(FeatureHosts.name == "FeatureHosts")
}

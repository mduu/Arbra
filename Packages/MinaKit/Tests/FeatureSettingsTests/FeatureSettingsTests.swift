import Testing

@testable import FeatureSettings

@Test func moduleIsLinked() {
    #expect(FeatureSettings.name == "FeatureSettings")
}

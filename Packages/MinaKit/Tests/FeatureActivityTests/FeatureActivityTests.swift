import Testing

@testable import FeatureActivity

@Test func moduleIsLinked() {
    #expect(FeatureActivity.name == "FeatureActivity")
}

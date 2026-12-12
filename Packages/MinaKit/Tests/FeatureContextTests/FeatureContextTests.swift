import Testing

@testable import FeatureContext

@Test func moduleIsLinked() {
    #expect(FeatureContext.name == "FeatureContext")
}

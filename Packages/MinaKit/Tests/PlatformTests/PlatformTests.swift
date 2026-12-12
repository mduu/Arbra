import Testing

@testable import Platform

@Test func moduleIsLinked() {
    #expect(Platform.name == "Platform")
}

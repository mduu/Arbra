import Testing

@testable import AgentAccess

@Test func moduleIsLinked() {
    #expect(AgentAccess.name == "AgentAccess")
}

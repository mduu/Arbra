import Testing

@testable import FeatureKnowledge

struct ProposalTextTests {
    @Test func kinds() {
        #expect(ProposalText.kind("page") == "New page")
        #expect(ProposalText.kind("change") == "Change to a page")
        #expect(ProposalText.kind("memory") == "Memory entry")
        #expect(ProposalText.acceptHelp("memory").contains("memory"))
    }
}

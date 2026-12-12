import MinaCore
import Testing

@testable import FeatureKnowledge

@Suite struct KnowledgeTextTests {
    @Test func splitsCommaSeparatedValues() {
        #expect(KnowledgeText.list(" process, domain,, process ,") == ["process", "domain"])
        #expect(KnowledgeText.list("").isEmpty)
    }

    @Test func makesOneLine() {
        #expect(KnowledgeText.oneLine("  How refunds\n flow \n\nback. ") == "How refunds flow back.")
    }

    @Test func selectionKnowsItsTopic() throws {
        let id = try #require(ItemID("b9t4m6qz"))
        #expect(KnowledgeSelection.topic(id).topicID == id)
        #expect(KnowledgeSelection.page(id, "refunds").topicID == id)
        #expect(KnowledgeSelection.memory(id, "2026-12-09-x").topicID == id)
    }
}

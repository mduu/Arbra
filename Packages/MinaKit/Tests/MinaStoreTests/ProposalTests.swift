import Foundation
import MinaCore
import Testing

@testable import MinaStore

struct ProposalTests {
    func setUp() async throws -> (TemporaryContainer, KnowledgeTopic) {
        let container = TemporaryContainer()
        try await container.store.prepare()
        try await container.store.load()
        let topic = try await container.store.addTopic(title: "Payments")
        _ = try await container.store.addPage(title: "Refunds", to: topic.id)
        return (container, topic)
    }

    func propose(_ store: ContainerStore, _ topic: KnowledgeTopic, kind: String, title: String, text: String)
        async throws
        -> KnowledgeProposal
    {
        try await store.writeKnowledgeProposal(
            KnowledgeProposal(
                topicID: topic.id, kind: kind, title: title, summary: "One line.", text: text, source: nil),
            hostID: "h7pc3m2a")
        let loaded = try await store.load()
        return try #require(loaded.proposals.first { $0.title == title })
    }

    @Test func newPageAndChangeOfAnExistingPage() async throws {
        let (container, topic) = try await setUp()
        let page = try await propose(
            container.store, topic, kind: "page", title: "Chargebacks", text: "How chargebacks work.")
        #expect(page.hostID == "h7pc3m2a")
        try await container.store.accept(page, text: "How chargebacks work, edited.")
        let change = try await propose(
            container.store, topic, kind: "change", title: "refunds", text: "New refund text.")
        try await container.store.accept(change, text: change.text)
        let snapshot = try await container.store.load()
        let pages = try #require(snapshot.topic(topic.id)?.pages)
        #expect(pages.first { $0.title == "Chargebacks" }?.body == "How chargebacks work, edited.\n")
        #expect(pages.first { $0.title == "Refunds" }?.body == "New refund text.\n")
        #expect(pages.count == 2)
        #expect(snapshot.proposals.isEmpty)
    }

    @Test func memoryAndDismiss() async throws {
        let (container, topic) = try await setUp()
        let memory = try await propose(
            container.store, topic, kind: "memory", title: "", text: "Retries capped at three.")
        try await container.store.accept(memory, text: memory.text)
        let dismissed = try await propose(container.store, topic, kind: "page", title: "Noise", text: "Not useful.")
        try await container.store.dismiss(dismissed)
        let snapshot = try await container.store.load()
        let entries = try #require(snapshot.topic(topic.id)?.memory)
        #expect(entries.count == 1)
        #expect(entries.first?.summary == "One line.")
        #expect(entries.first?.body == "Retries capped at three.\n")
        #expect(snapshot.topic(topic.id)?.pages.contains { $0.title == "Noise" } == false)
        #expect(snapshot.proposals.isEmpty)
    }

    @Test func titleFallsBackToTheFirstHeading() {
        let proposal = KnowledgeProposal(
            topicID: ItemID.random(), kind: "page", title: " ", summary: nil, text: "", source: nil)
        #expect(ContainerStore.title(of: proposal, text: "\n## Card disputes\nText") == "Card disputes")
        #expect(ContainerStore.title(of: proposal, text: "") == "Proposed page")
    }
}

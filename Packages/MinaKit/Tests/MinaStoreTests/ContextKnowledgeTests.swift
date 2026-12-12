import Foundation
import MinaCore
import Testing

@testable import MinaStore

struct ContextKnowledgeTests {
    @Test func readsTheSpecContextAndKeepsUnknownKeys() async throws {
        let container = TemporaryContainer()
        let path = "contexts/team-k2v8w1rd.md"
        try container.write(
            """
            ---
            id: k2v8w1rd
            name: Team
            host: h7pc3m2a
            run:
              allowed: true
              tools: [Read, Grep, "Bash(git *)"]
              mcp: [monitoring, chat]
              limit-minutes: 30
            repositories:
              - github: example/feed-service
                working: true
              - path: ~/Dev/Git/scratch
            knowledge: [b9t4m6qz]
            documents:
              - path: ~/Documents/Specs/feed.pdf
            extra: keep
            ---
            We own the feed.
            """, to: path)
        let snapshot = try await container.store.load()
        var context = try #require(snapshot.contexts.first)
        #expect(context.host == "h7pc3m2a")
        #expect(
            context.run
                == RunSettings(
                    allowed: true, tools: ["Read", "Grep", "Bash(git *)"], mcp: ["monitoring", "chat"], limitMinutes: 30
                ))
        #expect(context.workingRepository?.github == "example/feed-service")
        #expect(context.repositories.last?.path == "~/Dev/Git/scratch")
        #expect(context.documents == ["~/Documents/Specs/feed.pdf"])
        context.name = "Team (renamed)"
        try await container.store.update(context)
        let text = try container.read(path)
        #expect(text.contains("extra: keep"))
        #expect(text.contains("name: Team (renamed)"))
        #expect(text.contains("Bash(git *)"))
        #expect(try await container.store.load().contexts.first == context)
    }

    @Test func topicsPagesAndMemory() async throws {
        let container = TemporaryContainer()
        try await container.store.prepare()
        try await container.store.load()
        let topic = try await container.store.addTopic(title: "Payments")
        var page = try await container.store.addPage(title: "Refunds", to: topic.id)
        page.summary = "How refunds flow."
        page.body = "A refund starts in the back office."
        try await container.store.update(page, in: topic.id)
        try container.write(
            "---\ndate: 2026-12-09\nsource: 7k3m9pqa\nsummary: Retries are capped at three.\n---\nFound while fixing.\n",
            to: "knowledge/payments/memory/2026-12-09-retries.md")
        let snapshot = try await container.store.load()
        let loaded = try #require(snapshot.topics.first)
        #expect(loaded.pages.map(\.title) == ["Refunds"])
        #expect(loaded.pages.first?.summary == "How refunds flow.")
        #expect(loaded.index == "- Refunds (refunds): How refunds flow.")
        #expect(loaded.memory.first?.summary == "Retries are capped at three.")
        try await container.store.deleteMemory("2026-12-09-retries", in: topic.id)
        #expect(try await container.store.load().topics.first?.memory.isEmpty == true)
    }

    @Test func contextsInheritThroughSettingsGroupListAndTask() async throws {
        let container = TemporaryContainer()
        try await container.store.prepare()
        try await container.store.load()
        let me = try await container.store.addContext(name: "Me")
        let work = try await container.store.addContext(name: "Work")
        let team = try await container.store.addContext(name: "Team")
        try await container.store.setPersonalContexts([me.id])
        var group = try await container.store.addGroup(title: "Work")
        group.contexts = [work.id]
        try await container.store.update(group)
        var list = try await container.store.addList(title: "Team", group: group.id)
        list.contexts = ContextChoice(added: [team.id], removed: [me.id])
        try await container.store.update(list)
        var task = try await container.store.addTask(title: "Thing", to: .list(list.id))
        task.contexts = ContextChoice(removed: [work.id])
        try await container.store.update(task)
        let snapshot = try await container.store.load()
        let reloaded = try #require(snapshot.task(task.id))
        let effective = snapshot.effectiveContexts(of: reloaded)
        #expect(effective.map(\.id) == [team.id])
        #expect(effective.map(\.origin) == [.list])
        #expect(snapshot.effectiveContexts(of: .inbox).map(\.id) == [me.id])
    }
}

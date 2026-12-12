import Foundation
import MinaCore
import Testing

@testable import MinaStore

struct RemoteControlTests {
    @Test func inheritsAndRoundTrips() async throws {
        let container = TemporaryContainer()
        try container.write("---\nformat: 1\nremote-control: true\n---\n", to: "mina.md")
        try container.write("---\nid: a3v7t9pk\ntitle: Check\n---\n", to: "inbox/check-a3v7t9pk.md")
        let snapshot = try await container.store.load()
        let id = try #require(ItemID("a3v7t9pk"))
        var task = try #require(snapshot.task(id))
        #expect(snapshot.remoteControl(of: task) == InheritedValue(value: true, origin: .settings))
        task.remoteControl = false
        try await container.store.update(task)
        #expect(try container.read("inbox/check-a3v7t9pk.md").contains("remote-control: false"))
        let reloaded = try await container.store.load()
        let again = try #require(reloaded.task(task.id))
        #expect(reloaded.remoteControl(of: again) == InheritedValue(value: false, origin: .task))
    }
}

struct MissingCreatedTests {
    /// Regression: a task file without `created` got `created: 0001-…` written on its next update.
    @Test func missingCreatedIsNotWritten() async throws {
        let container = TemporaryContainer()
        try container.write("---\nformat: 1\n---\n", to: "mina.md")
        try container.write("---\nid: a3v7t9pk\ntitle: Check\n---\n", to: "inbox/check-a3v7t9pk.md")
        let snapshot = try await container.store.load()
        var task = try #require(snapshot.allTasks.first)
        task.flagged = true
        try await container.store.update(task)
        #expect(!(try container.read("inbox/check-a3v7t9pk.md").contains("created")))
    }
}

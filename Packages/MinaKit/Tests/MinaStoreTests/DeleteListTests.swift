import Foundation
import MinaCore
import Testing

@testable import MinaStore

struct DeleteListTests {
    @Test func deletingAListMovesItsTasksToTheInboxOrDropsThem() async throws {
        let container = TemporaryContainer()
        try await container.store.prepare()
        try await container.store.load()
        let keep = try await container.store.addList(title: "Keep tasks")
        let drop = try await container.store.addList(title: "Drop tasks")
        let kept = try await container.store.addTask(title: "Moves to the Inbox", to: .list(keep.id))
        _ = try await container.store.addTask(title: "Goes with its list", to: .list(drop.id))
        try await container.store.deleteList(keep.id, movingTasksTo: .inbox)
        try await container.store.deleteList(drop.id, movingTasksTo: nil)
        let snapshot = try await container.store.load()
        #expect(snapshot.lists.isEmpty)
        #expect(snapshot.tasks(in: .inbox).map(\.id) == [kept.id])
        #expect(snapshot.allTasks.count == 1)
        #expect(!FileManager.default.fileExists(atPath: container.root.appending(path: "lists/keep-tasks").path))
    }

    @Test func deletingAGroupKeepsItsLists() async throws {
        let container = TemporaryContainer()
        try await container.store.prepare()
        try await container.store.load()
        let group = try await container.store.addGroup(title: "Work")
        let list = try await container.store.addList(title: "Team", group: group.id)
        try await container.store.deleteGroup(group.id)
        let snapshot = try await container.store.load()
        #expect(snapshot.groups.isEmpty)
        #expect(snapshot.list(list.id)?.group == nil)
    }

    /// Regression: deleting a list removed its whole folder, also files the index could not read, and dropped the
    /// cached documents of another list whose folder name starts the same (`team`, `team-2`).
    @Test func deletingAListKeepsUnknownFilesAndOtherLists() async throws {
        let container = TemporaryContainer()
        try await container.store.prepare()
        try await container.store.load()
        let team = try await container.store.addList(title: "Team")
        let other = try await container.store.addList(title: "Team 2")
        try container.write("not frontmatter, the index skips it", to: "lists/team/notes.txt")
        try await container.store.deleteList(team.id, movingTasksTo: .inbox)
        #expect(FileManager.default.fileExists(atPath: container.root.appending(path: "lists/team/notes.txt").path))
        let snapshot = try await container.store.load()
        #expect(snapshot.list(other.id) != nil)
        #expect(snapshot.list(team.id) == nil)
    }
}

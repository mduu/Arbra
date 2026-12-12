import Foundation
import MinaCore
import Testing

@testable import MinaStore

struct DuplicateIDTests {
    /// Regression: a list folder copied in the Finder repeated its id, and the sidebar crashed on duplicate keys.
    @Test func duplicateListsAndGroupsAreReportedNotLoadedTwice() async throws {
        let container = TemporaryContainer()
        try await container.store.prepare()
        try container.write("---\nid: q4n2c7xe\ntitle: Team\n---\n", to: "lists/team/_list.md")
        try container.write("---\nid: q4n2c7xe\ntitle: Team copy\n---\n", to: "lists/team copy/_list.md")
        try container.write("---\nid: g7w3k9pa\ntitle: Work\n---\n", to: "groups/work-g7w3k9pa.md")
        try container.write("---\nid: g7w3k9pa\ntitle: Work 2\n---\n", to: "groups/work-copy-g7w3k9pa.md")
        let snapshot = try await container.store.load()
        #expect(snapshot.lists.count == 1)
        #expect(snapshot.groups.count == 1)
        #expect(snapshot.problems.values.contains { $0.contains("same id") })
    }

    /// Regression: with two context files of the same id, the index used the first and updates wrote the second.
    @Test func updatesWriteTheContextTheIndexShows() async throws {
        let container = TemporaryContainer()
        try await container.store.prepare()
        try container.write("---\nid: k2v8w1rd\nname: Team\n---\n", to: "contexts/a-team-k2v8w1rd.md")
        try container.write("---\nid: k2v8w1rd\nname: Team copy\n---\n", to: "contexts/b-team-copy-k2v8w1rd.md")
        let snapshot = try await container.store.load()
        var context = try #require(snapshot.contexts.first)
        #expect(snapshot.contexts.count == 1)
        context.body = "Edited."
        try await container.store.update(context)
        #expect(
            try container.read("contexts/\(context.name == "Team" ? "a-team" : "b-team-copy")-k2v8w1rd.md").contains(
                "Edited."))
    }
}

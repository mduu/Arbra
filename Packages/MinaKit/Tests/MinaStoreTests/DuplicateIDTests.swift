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
}

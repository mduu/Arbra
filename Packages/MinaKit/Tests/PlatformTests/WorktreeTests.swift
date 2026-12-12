import Foundation
import MinaCore
import Testing

@testable import Platform

struct WorktreeTests {
    @Test func makesAWorktreeOnATaskBranchAndReusesIt() async throws {
        let root = FileManager.default.temporaryDirectory.appending(
            path: "mina-wt-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = root.appending(path: "repo", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: repository, withIntermediateDirectories: true)
        try await WorktreeManager.git(["init", "--quiet", "-b", "main"], in: repository)
        try Data("hello\n".utf8).write(to: repository.appending(path: "README.md"))
        try await WorktreeManager.git(["add", "."], in: repository)
        try await WorktreeManager.git(
            ["-c", "user.name=Test", "-c", "user.email=t@example.com", "commit", "--quiet", "-m", "init"],
            in: repository)

        let manager = WorktreeManager(storage: root.appending(path: "storage", directoryHint: .isDirectory))
        let id = try #require(ItemID("7k3m9pqa"))
        let ref = RepositoryRef(path: repository.path, working: true)
        let folder = try await manager.prepare(ref, taskID: id, title: "Clean up tracking")
        #expect(FileManager.default.fileExists(atPath: folder.appending(path: "README.md").path))
        let branch = try await WorktreeManager.git(["rev-parse", "--abbrev-ref", "HEAD"], in: folder)
        #expect(branch.trimmingCharacters(in: .whitespacesAndNewlines) == "mina/clean-up-tracking-7k3m9pqa")
        #expect(try await manager.prepare(ref, taskID: id, title: "Clean up tracking") == folder)
        #expect(await !manager.isDirty(folder))
        try Data("change\n".utf8).write(to: folder.appending(path: "README.md"))
        #expect(await manager.isDirty(folder))
    }
}

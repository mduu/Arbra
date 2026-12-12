import Foundation
import Testing

@testable import Platform

struct ClaudeTrustTests {
    let folder = FileManager.default.temporaryDirectory.appending(
        path: "trust-\(UUID().uuidString)", directoryHint: .isDirectory)

    @Test func trustsOnlyTheFolderAndKeepsTheRest() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "claude.json")
        let worktree = folder.appending(path: "wt", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: worktree, withIntermediateDirectories: true)
        let other =
            #"{"numStartups": 42, "projects": {"/elsewhere": {"allowedTools": ["Bash"], "hasTrustDialogAccepted": false}}}"#
        try Data(other.utf8).write(to: file)
        let trust = ClaudeTrust(configuration: file)
        #expect(!trust.isTrusted(worktree))
        try trust.trust(worktree)
        #expect(trust.isTrusted(worktree))
        let root = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        #expect(root["numStartups"] as? Int == 42)
        let projects = try #require(root["projects"] as? [String: Any])
        let elsewhere = try #require(projects["/elsewhere"] as? [String: Any])
        #expect(elsewhere["hasTrustDialogAccepted"] as? Bool == false)
        #expect(elsewhere["allowedTools"] as? [String] == ["Bash"])
        #expect(FileManager.default.fileExists(atPath: file.path + ".mina-backup"))
    }

    @Test func leavesUnreadableConfigurationAlone() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "claude.json")
        try Data("not json".utf8).write(to: file)
        try ClaudeTrust(configuration: file).trust(folder)
        #expect(try String(contentsOf: file, encoding: .utf8) == "not json")
    }
}

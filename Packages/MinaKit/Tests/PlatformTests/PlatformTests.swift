import Foundation
import Testing

@testable import Platform

struct FileSystemTests {
    @Test func writesReadsAndRemoves() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "mina-fs-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let fileSystem = CoordinatedFileSystem()
        let file = root.appending(path: "a/b/c.md")
        try fileSystem.write(Data("hello".utf8), to: file)
        #expect(try fileSystem.read(file) == Data("hello".utf8))
        #expect(try fileSystem.contents(of: root.appending(path: "a/b")).map(\.lastPathComponent) == ["c.md"])
        try fileSystem.remove(file)
        #expect(!fileSystem.exists(file))
        #expect(try fileSystem.contents(of: root.appending(path: "missing")).isEmpty)
    }
}

struct DataRootTests {
    @Test func argumentWins() {
        let defaults = UserDefaults(suiteName: "mina-test-\(UUID().uuidString)") ?? .standard
        let root = DataRoot.resolve(arguments: ["Mina", "--data-root=/tmp/mina-x"], defaults: defaults)
        #expect(root == DataRoot(url: URL(filePath: "/tmp/mina-x", directoryHint: .isDirectory), kind: .folder))
    }

    @Test func folderSettingIsUsed() {
        let defaults = UserDefaults(suiteName: "mina-test-\(UUID().uuidString)") ?? .standard
        defaults.set("/tmp/mina-y", forKey: DataRoot.folderDefaultsKey)
        #expect(DataRoot.resolve(arguments: ["Mina"], defaults: defaults).url.path == "/tmp/mina-y")
    }
}

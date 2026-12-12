import Foundation
import Testing

@testable import FeatureSessions

struct ExternalTerminalScriptTests {
    @Test func quotesEveryValueAndDeletesItself() {
        let script = ExternalTerminalScript.script(
            executable: "/usr/local/bin/claude", arguments: ["--resume", "it's"],
            directory: URL(fileURLWithPath: "/w/a b"))
        #expect(script == "#!/bin/zsh -l\nrm -f \"$0\"\ncd '/w/a b' && '/usr/local/bin/claude' '--resume' 'it'\\''s'\n")
    }

    /// The arguments arrive unexpanded, the script runs in its directory and is gone afterwards.
    @Test func runsForReal() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "ets-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = try await ExternalTerminalScript.write(
            executable: "/usr/bin/printf", arguments: ["%s|", "$(whoami)", "a b"], directory: folder, in: folder)
        #expect(FileManager.default.isExecutableFile(atPath: file.path))
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = [file.path]
        process.standardOutput = pipe
        try process.run()
        process.waitUntilExit()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        #expect(output == "$(whoami)|a b|")
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }
}

/// The store runs a real program in a PTY (no agent) and reports its exit.
@MainActor
struct TerminalViewStoreTests {
    @Test func reportsTheExitCodeAndTerminates() async throws {
        let store = TerminalViewStore(defaults: try #require(UserDefaults(suiteName: "store-\(UUID().uuidString)")))
        let id = UUID()
        let code = await withCheckedContinuation { continuation in
            store.start(
                id: id, executable: "/bin/sh", arguments: ["-c", "exit 3"], environment: [:],
                directory: FileManager.default.temporaryDirectory
            ) { code in
                continuation.resume(returning: code)
            }
            #expect(store.isRunning(id))
        }
        #expect(code == 3)
        #expect(!store.isRunning(id))
        #expect(store.view(for: id) != nil)
        store.terminate(id)
        #expect(store.view(for: id) == nil)
    }

    @Test func terminateEndsARunningProgram() throws {
        let store = TerminalViewStore(defaults: try #require(UserDefaults(suiteName: "store-\(UUID().uuidString)")))
        let id = UUID()
        store.start(
            id: id, executable: "/bin/sleep", arguments: ["30"], environment: [:],
            directory: FileManager.default.temporaryDirectory, onExit: { _ in })
        #expect(store.isRunning(id))
        store.terminate(id)
        #expect(!store.isRunning(id))
        #expect(!store.sessions.contains(id))
    }
}

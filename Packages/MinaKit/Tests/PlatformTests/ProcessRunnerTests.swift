import Foundation
import Testing

@testable import Platform

struct SystemProcessRunnerTests {
    @Test func capturesStandardOutput() async throws {
        let output = try await SystemProcessRunner().output(of: "echo", arguments: ["hello", "mina"])
        #expect(output == "hello mina")
    }

    @Test func passesArgumentsWithoutShellInterpretation() async throws {
        let output = try await SystemProcessRunner().output(of: "echo", arguments: ["$(whoami); rm -rf /"])
        #expect(output == "$(whoami); rm -rf /")
    }

    @Test func reportsNonZeroExitCodes() async throws {
        await #expect(throws: ProcessRunnerError.self) {
            _ = try await SystemProcessRunner().output(of: "false", arguments: [])
        }
    }

    @Test func unknownToolsAreNotFound() async throws {
        await #expect(throws: ProcessRunnerError.executableNotFound("mina-does-not-exist")) {
            _ = try await SystemProcessRunner().output(of: "mina-does-not-exist", arguments: [])
        }
    }

    /// Regression: under load a chunk read by the pipe's readability handler could be appended after the output
    /// was already returned, so a process's output came back incomplete now and then (flaky git-based tests).
    @Test func neverLosesOutputUnderLoad() async throws {
        let seq = try #require(ExecutableLocator.locate("seq"))
        let expected = (1...5_000).map(String.init).joined(separator: "\n") + "\n"
        let outputs = try await withThrowingTaskGroup(of: String.self) { group in
            for _ in 0..<200 {
                group.addTask {
                    try await SystemProcessRunner().run(seq, arguments: ["1", "5000"], workingDirectory: nil)
                        .standardOutput
                }
            }
            return try await group.reduce(into: []) { $0.append($1) }
        }
        #expect(outputs.allSatisfy { $0 == expected })
    }

    /// Regression: cancelling right after the start terminated a process that wasn't
    /// running yet; `Process.terminate()` then raised an Objective-C exception and the app aborted.
    @Test func cancellingAtOnceNeverCrashes() async throws {
        let sleep = try #require(ExecutableLocator.locate("sleep"))
        for _ in 0..<50 {
            let run = Task {
                try await SystemProcessRunner().run(sleep, arguments: ["30"], workingDirectory: nil)
            }
            run.cancel()
            // Either never started or terminated: it ends long before the 30 seconds.
            _ = try? await run.value
        }
    }

    @Test func locatorSearchesHomebrew() {
        #expect(ExecutableLocator.searchDirectories.contains("/opt/homebrew/bin"))
        #expect(ExecutableLocator.locate("ls") != nil)
    }
}

struct ProcessInputTests {
    @Test func writesStandardInput() async throws {
        let cat = try #require(ExecutableLocator.locate("cat"))
        let result = try await SystemProcessRunner().run(
            cat, arguments: [], workingDirectory: nil, input: Data(String(repeating: "x", count: 200_000).utf8))
        #expect(result.standardOutput.count == 200_000)
    }
}

struct ProcessCancellationTests {
    @Test func cancellationTerminatesTheChild() async throws {
        let sleep = try #require(ExecutableLocator.locate("sleep"))
        let start = Date.now
        let task = Task { try await SystemProcessRunner().run(sleep, arguments: ["30"], workingDirectory: nil) }
        try await Task.sleep(for: .milliseconds(300))
        task.cancel()
        _ = try? await task.value
        #expect(Date.now.timeIntervalSince(start) < 10)
    }

    @Test func nonUTF8OutputIsKept() async throws {
        let printf = try #require(ExecutableLocator.locate("printf"))
        let result = try await SystemProcessRunner().run(printf, arguments: ["caf\\351"], workingDirectory: nil)
        #expect(result.standardOutput.hasPrefix("caf"))
    }
}

struct ExecutableLocatorTests {
    @Test func dropsTheVariablesOfACallingClaudeCodeSession() {
        #expect(ExecutableLocator.isCallerSessionVariable("CLAUDECODE"))
        #expect(ExecutableLocator.isCallerSessionVariable("CLAUDE_CODE_ENTRYPOINT"))
        #expect(!ExecutableLocator.isCallerSessionVariable("CLAUDE_CONFIG_DIR"))
        #expect(ExecutableLocator.environment["PATH"]?.contains("/opt/homebrew/bin") == true)
    }

    @Test func absolutePathsAreCheckedDirectly() {
        #expect(ExecutableLocator.locate("/bin/ls")?.path == "/bin/ls")
        #expect(ExecutableLocator.locate("/bin/mina-does-not-exist") == nil)
    }
}

/// A runner that records calls and answers with a fixed result (no real process).
private final class RecordingRunner: ProcessRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var calls: [(executable: URL, arguments: [String])] = []
    let result: ProcessResult

    init(result: ProcessResult) { self.result = result }

    var recorded: [(executable: URL, arguments: [String])] {
        lock.lock()
        defer { lock.unlock() }
        return calls
    }

    func run(_ executable: URL, arguments: [String], workingDirectory: URL?, input: Data?) async throws
        -> ProcessResult
    {
        lock.withLock { calls.append((executable, arguments)) }
        return result
    }
}

struct GitRunnerTests {
    @Test func trimsTheOutputAndReportsTheBranch() async throws {
        let runner = RecordingRunner(result: ProcessResult(exitCode: 0, standardOutput: "main\n", standardError: ""))
        let branch = try await GitRunner(runner: runner).currentBranch(URL(fileURLWithPath: "/tmp"))
        #expect(branch == "main")
        #expect(runner.recorded.first?.arguments == ["rev-parse", "--abbrev-ref", "HEAD"])
    }

    @Test func aDetachedHeadHasNoBranch() async throws {
        let runner = RecordingRunner(result: ProcessResult(exitCode: 0, standardOutput: "HEAD", standardError: ""))
        #expect(try await GitRunner(runner: runner).currentBranch(URL(fileURLWithPath: "/tmp")) == nil)
    }

    @Test func failuresCarryTheMessage() async {
        let runner = RecordingRunner(
            result: ProcessResult(exitCode: 128, standardOutput: "", standardError: "fatal: not a git repository\n"))
        await #expect(
            throws: GitError.failed(command: "git status --porcelain", message: "fatal: not a git repository")
        ) {
            _ = try await GitRunner(runner: runner).isClean(URL(fileURLWithPath: "/tmp"))
        }
    }

    @Test func extraEnvironmentGoesThroughEnv() async throws {
        let runner = RecordingRunner(result: ProcessResult(exitCode: 0, standardOutput: "", standardError: ""))
        try await GitRunner(runner: runner).run(["status"], in: nil, environment: ["GIT_INDEX_FILE": "/tmp/index"])
        let call = try #require(runner.recorded.first)
        #expect(call.executable.path == "/usr/bin/env")
        #expect(call.arguments.first == "GIT_INDEX_FILE=/tmp/index")
        #expect(call.arguments.last == "status")
    }

    @Test func parsesGitHubRemotes() {
        #expect(GitHubRemote.ownerAndName(from: "git@github.com:mduu/mina.git").map { $0 == ("mduu", "mina") } == true)
        #expect(GitHubRemote.ownerAndName(from: "https://github.com/mduu/mina").map { $0 == ("mduu", "mina") } == true)
        #expect(GitHubRemote.ownerAndName(from: "https://gitlab.com/a/b") == nil)
    }
}

import Foundation
import Platform

/// Errors of the usage probe.
public enum ClaudeUsageProbeError: LocalizedError, Equatable {
    /// No `claude` executable was found.
    case notInstalled

    public var errorDescription: String? {
        switch self {
        case .notInstalled: String(localized: "Claude Code is not installed.")
        }
    }
}

/// Asks Claude Code for the subscription's limits with the smallest possible request, as Sylvra does: one turn of
/// the smallest model in an empty directory Mina owns, read-only tools, no MCP servers and no saved session. The
/// limits come from the `rate_limit_event` of the stream-json output (no credentials needed).
public struct ClaudeUsageProbe: Sendable {
    private let runner: any ProcessRunning
    private let locate: @Sendable (String) -> URL?

    public init(
        runner: any ProcessRunning = SystemProcessRunner(),
        locate: @escaping @Sendable (String) -> URL? = { ExecutableLocator.locate($0) }
    ) {
        self.runner = runner
        self.locate = locate
    }

    /// The current limits (`nil`: Claude Code reported none, e.g. on an API key instead of a subscription).
    public func probe() async throws -> ClaudeUsage? {
        guard let claude = locate("claude") else { throw ClaudeUsageProbeError.notInstalled }
        let result = try await runner.run(
            claude, arguments: Self.arguments, workingDirectory: try Self.isolatedDirectory(),
            input: Data("Reply with: ok".utf8))
        if let usage = ClaudeUsage.parse(streamJSON: result.standardOutput) { return usage }
        guard result.exitCode == 0 else {
            throw ProcessRunnerError.failed(
                exitCode: result.exitCode,
                standardError: Self.resultLine(of: result.standardOutput + result.standardError))
        }
        return nil
    }

    static let arguments = [
        "--print", "--output-format", "stream-json", "--verbose", "--model", "haiku", "--max-turns", "1",
        "--no-session-persistence", "--tools", "Read", "Grep", "Glob", "--permission-mode", "dontAsk",
        "--setting-sources", "user", "--strict-mcp-config",
    ]

    /// The final `result` message of stream-json output; other output (an error text) stays as it is.
    static func resultLine(of output: String) -> String {
        output.split(whereSeparator: \.isNewline).last { $0.hasPrefix("{") && $0.contains("\"type\":\"result\"") }
            .map(String.init) ?? output
    }

    /// Empty working directory owned by Mina (never a repository or the user's files).
    static func isolatedDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appending(
            path: "Mina-usage-probe", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}

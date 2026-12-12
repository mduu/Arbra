import DesignSystem
import Foundation
import Platform
import Testing

@testable import FeatureActivity

/// The subscription's limits come from the `rate_limit_event` in Claude Code's stream-json output.
struct ClaudeUsageTests {
    /// Resets in 2100: a window whose reset has passed is dropped, so a near date made the tests fail once it passed.
    static let output = """
        {"type":"system","subtype":"init","session_id":"s"}
        {"type":"rate_limit_event","rate_limit_info":{"status":"allowed","resetsAt":4102444800,\
        "rateLimitType":"five_hour","unifiedWindows":{\
        "five_hour":{"utilization":0.41,"resetsAt":4102444800,"status":"allowed"},\
        "seven_day":{"utilization":0.18,"resetsAt":4102963200,"status":"allowed"},\
        "seven_day_overage_included":{"utilization":0.24,"resetsAt":4102963200,"status":"allowed"}}},"session_id":"s"}
        {"type":"assistant","message":{"content":[{"type":"text","text":"ok"}]}}
        {"type":"result","subtype":"success","result":"ok","session_id":"s"}
        """

    @Test func readsTheWindowsFromStreamJSON() throws {
        let now = Date(timeIntervalSince1970: 1_795_510_000)
        let usage = try #require(ClaudeUsage.parse(streamJSON: Self.output, at: now))
        #expect(usage.fiveHour?.utilization == 0.41)
        #expect(usage.fiveHour?.resetsAt == Date(timeIntervalSince1970: 4_102_444_800))
        #expect(usage.week?.utilization == 0.18)
        #expect(usage.fable?.utilization == 0.24)
        #expect(abs((usage.fiveHour?.remaining(at: now) ?? 0) - 0.59) < 0.0001)
        #expect(ClaudeUsage.parse(streamJSON: #"{"type":"result","result":"ok"}"#) == nil)
    }

    @Test func aRejectedWindowIsBlocked() throws {
        let line = """
            {"type":"rate_limit_event","rate_limit_info":{"unifiedWindows":\
            {"five_hour":{"utilization":0.7,"resetsAt":4102444800,"status":"rejected"}}}}
            """
        let usage = try #require(ClaudeUsage.parse(streamJSON: line, at: Date(timeIntervalSince1970: 0)))
        #expect(usage.fiveHour?.isBlocked == true)
        #expect(usage.fiveHour?.remaining(at: Date(timeIntervalSince1970: 0)) == 0)
    }

    @Test func levelsTurnOrangeAtTwentyAndRedBelowTen() {
        #expect(ClaudeUsage.Level(remaining: 0.21) == .plenty)
        #expect(ClaudeUsage.Level(remaining: 0.20) == .low)
        #expect(ClaudeUsage.Level(remaining: 0.10) == .low)
        #expect(ClaudeUsage.Level(remaining: 0.09) == .critical)
    }

    @Test func aWindowPastItsResetIsFullAgain() {
        let reset = Date(timeIntervalSince1970: 1000)
        let window = ClaudeUsage.Window(utilization: 0.95, resetsAt: reset)
        #expect(window.remaining(at: reset.addingTimeInterval(-1)) < 0.06)
        #expect(window.remaining(at: reset) == 1)
        #expect(ClaudeUsage.Window(utilization: 0.5, resetsAt: nil, isBlocked: true).remaining() == 0)
    }

    @Test func keepsFableUntilItResetsWhenALaterCallDoesNotReportIt() {
        let now = Date(timeIntervalSince1970: 1000)
        let fable = ClaudeUsage.Window(utilization: 0.24, resetsAt: now.addingTimeInterval(500))
        let earlier = ClaudeUsage(fable: fable, updatedAt: now)
        let later = ClaudeUsage(fiveHour: .init(utilization: 0.5, resetsAt: nil), updatedAt: now.addingTimeInterval(10))
        #expect(earlier.merging(later).fable == fable)
        #expect(earlier.merging(later).fiveHour?.utilization == 0.5)
        let afterReset = ClaudeUsage(updatedAt: now.addingTimeInterval(600))
        #expect(earlier.merging(afterReset).fable == nil)
    }

    @MainActor @Test func modelMergesReportsAndProbes() async {
        let model = ClaudeUsageModel()
        model.probe = { ClaudeUsage.parse(streamJSON: ClaudeUsageTests.output) }
        await model.refreshIfOlder(than: 300)
        #expect(model.usage?.week?.utilization == 0.18)
        model.update(ClaudeUsage(week: .init(utilization: 0.3, resetsAt: nil)))
        #expect(model.usage?.week?.utilization == 0.3)
        #expect(model.usage?.fable?.utilization == 0.24)
    }

    @MainActor @Test func freshValuesAreNotProbedAgain() async {
        let model = ClaudeUsageModel(usage: ClaudeUsage(week: .init(utilization: 0.5, resetsAt: nil)))
        model.probe = { ClaudeUsage(week: .init(utilization: 0.9, resetsAt: nil)) }
        await model.refreshIfOlder(than: 300)
        #expect(model.usage?.week?.utilization == 0.5)
        await model.refreshIfOlder(than: 300, now: .now.addingTimeInterval(301))
        #expect(model.usage?.week?.utilization == 0.9)
    }

    @MainActor @Test func aFailedProbeIsReported() async {
        let model = ClaudeUsageModel()
        model.probe = { throw ClaudeUsageProbeError.notInstalled }
        await model.refresh()
        #expect(model.failure != nil)
        #expect(model.usage == nil)
    }
}

/// Answers every run with a fixed result and remembers the arguments (no real `claude`).
private final class FakeRunner: ProcessRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var lastArguments: [String] = []
    private var lastDirectory: URL?
    let result: ProcessResult

    init(result: ProcessResult) { self.result = result }

    var arguments: [String] {
        lock.lock()
        defer { lock.unlock() }
        return lastArguments
    }

    var directory: URL? {
        lock.lock()
        defer { lock.unlock() }
        return lastDirectory
    }

    func run(_ executable: URL, arguments: [String], workingDirectory: URL?, input: Data?) async throws
        -> ProcessResult
    {
        lock.withLock {
            lastArguments = arguments
            lastDirectory = workingDirectory
        }
        return result
    }
}

struct ClaudeUsageProbeTests {
    private let claude = URL(fileURLWithPath: "/usr/local/bin/claude")

    @Test func runsTheSmallestIsolatedRequestAndReadsTheLimits() async throws {
        let runner = FakeRunner(
            result: ProcessResult(exitCode: 0, standardOutput: ClaudeUsageTests.output, standardError: ""))
        let probe = ClaudeUsageProbe(runner: runner, locate: { [claude] _ in claude })
        let usage = try await probe.probe()
        #expect(usage?.week?.utilization == 0.18)
        #expect(runner.arguments.contains("haiku"))
        #expect(runner.arguments.contains("stream-json"))
        #expect(runner.arguments.contains("--no-session-persistence"))
        #expect(runner.arguments.contains("--strict-mcp-config"))
        #expect(runner.directory?.lastPathComponent == "Mina-usage-probe")
    }

    @Test func aMissingClaudeIsReported() async {
        let probe = ClaudeUsageProbe(
            runner: FakeRunner(result: .init(exitCode: 0, standardOutput: "", standardError: "")), locate: { _ in nil })
        await #expect(throws: ClaudeUsageProbeError.notInstalled) { _ = try await probe.probe() }
    }

    @Test func aFailedRunWithoutLimitsThrows() async {
        let runner = FakeRunner(result: ProcessResult(exitCode: 1, standardOutput: "Not logged in", standardError: ""))
        let probe = ClaudeUsageProbe(runner: runner, locate: { [claude] _ in claude })
        await #expect(throws: ProcessRunnerError.self) { _ = try await probe.probe() }
    }

    @Test func usesTheResultLine() {
        #expect(ClaudeUsageProbe.resultLine(of: ClaudeUsageTests.output).contains("\"subtype\":\"success\""))
        #expect(ClaudeUsageProbe.resultLine(of: "Not logged in") == "Not logged in")
    }
}

@MainActor
struct UsageRingsColorTests {
    @Test func usesWarningAtTwentyAndCriticalBelowTen() {
        let palette = MinaTheme.default.palette(for: .light)
        #expect(UsageRingsView.color(for: 0.5, palette: palette) == palette.primary)
        #expect(UsageRingsView.color(for: 0.2, palette: palette) == palette.warning)
        #expect(UsageRingsView.color(for: 0.05, palette: palette) == palette.critical)
        #expect(UsageRingsView.aiColors.count == AIAccent.gradientHex.count)
    }
}

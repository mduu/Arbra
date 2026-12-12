import Foundation
import MinaCore
import Testing

@testable import FeatureAutomations

@Suite struct AutomationFormatTests {
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    @Test(arguments: [
        (0, "0 s"), (45, "45 s"), (60, "1 min"), (59 * 60 + 59, "59 min"), (3600, "1 h"), (3900, "1 h 5 min"),
    ])
    func duration(seconds: Int, text: String) {
        #expect(AutomationFormat.duration(from: start, to: start.addingTimeInterval(Double(seconds))) == text)
    }

    @Test func durationNeverNegative() {
        #expect(AutomationFormat.duration(from: start, to: start.addingTimeInterval(-30)) == "0 s")
    }

    @Test func unfinishedRunCountsToNow() {
        let run = AutomationRun(id: "r", automation: .random(), task: .random(), started: start)
        #expect(AutomationFormat.duration(of: run, now: start.addingTimeInterval(180)) == "3 min")
        var finished = run
        finished.finished = start.addingTimeInterval(20)
        #expect(AutomationFormat.duration(of: finished, now: start.addingTimeInterval(180)) == "20 s")
    }

    @Test func nextRunText() {
        #expect(AutomationFormat.nextRun(start.addingTimeInterval(30), now: start) == "Next run in less than a minute")
        #expect(AutomationFormat.nextRun(start.addingTimeInterval(25 * 60), now: start) == "Next run in 25 min")
        #expect(
            AutomationFormat.nextRun(start.addingTimeInterval(3 * 3600 + 600), now: start) == "Next run in 3 h 10 min")
        #expect(AutomationFormat.nextRun(start.addingTimeInterval(3 * 86_400), now: start).hasPrefix("Next run "))
        #expect(AutomationFormat.nextRun(nil, now: start) == "No next run")
        #expect(AutomationFormat.nextRun(start.addingTimeInterval(600), now: start, enabled: false) == "Off")
    }

    @Test func togglingWeekdays() {
        #expect(AutomationFormat.toggling(6, in: [1, 2, 3, 4, 5]) == [1, 2, 3, 4, 5, 6])
        #expect(AutomationFormat.toggling(1, in: [1, 2]) == [2])
        // Every day ([]) minus Sunday.
        #expect(AutomationFormat.toggling(7, in: []) == [1, 2, 3, 4, 5, 6])
        // All seven become every day.
        #expect(AutomationFormat.toggling(7, in: [1, 2, 3, 4, 5, 6]) == [])
        // The last day stays on.
        #expect(AutomationFormat.toggling(3, in: [3]) == [3])
        #expect(AutomationFormat.runs(on: 4, days: []))
        #expect(!AutomationFormat.runs(on: 6, days: [1, 2, 3, 4, 5]))
    }

    @Test func switchingTriggerKind() {
        let daily = Schedule(days: [1, 2, 3, 4, 5], at: (9, 30))
        #expect(AutomationFormat.kind(of: daily) == .daily)
        let repeating = AutomationFormat.switching(daily, to: .repeating)
        #expect(AutomationFormat.kind(of: repeating) == .repeating)
        #expect(repeating.everyMinutes == 30)
        #expect(repeating.days == [1, 2, 3, 4, 5])
        let back = AutomationFormat.switching(repeating, to: .daily)
        #expect(back.everyMinutes == nil)
        #expect(back.at?.hour == 8 && back.at?.minute == 0)
    }

    @Test func intervals() {
        #expect(AutomationFormat.intervalChoices(current: 30) == [15, 30, 60, 120])
        #expect(AutomationFormat.intervalChoices(current: 45) == [15, 30, 45, 60, 120])
        #expect(AutomationFormat.intervalChoices(current: nil) == [15, 30, 60, 120])
        #expect(AutomationFormat.intervalText(15) == "15 min")
        #expect(AutomationFormat.intervalText(120) == "2 h")
    }

    @Test func runsNewestFirst() {
        let old = AutomationRun(id: "a", automation: .random(), task: .random(), started: start)
        let new = AutomationRun(id: "b", automation: .random(), task: .random(), started: start.addingTimeInterval(60))
        #expect(AutomationFormat.newestFirst([old, new]).map(\.id) == ["b", "a"])
    }

    @Test func markdownFallsBackToPlainText() {
        #expect(String(AutomationFormat.markdown("**Done** today").characters) == "Done today")
        #expect(String(AutomationFormat.markdown("line one\nline two").characters) == "line one\nline two")
    }

    @Test func timeRoundTrip() {
        let time = AutomationFormat.time(of: AutomationFormat.date(for: (7, 45)))
        #expect(time.hour == 7 && time.minute == 45)
    }
}

import Foundation
import MinaCore

/// How an automation's trigger is edited: once a day at a time, or repeating within working hours.
public enum TriggerKind: String, CaseIterable, Hashable, Sendable {
    case daily
    case repeating

    public var label: String {
        switch self {
        case .daily: "Daily at a time"
        case .repeating: "Repeating within hours"
        }
    }
}

/// Pure text and edit helpers for the automation views.
public enum AutomationFormat {
    /// Interval choices for repeating triggers, in minutes.
    public static let intervals = [15, 30, 60, 120]

    /// Short weekday names, Monday first (weekday 1 … 7 in `Schedule.days`).
    public static let weekdayShortNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    /// Full weekday names, Monday first.
    public static let weekdayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    /// "45 s", "3 min", "1 h 5 min": the time from `start` to `end`.
    public static func duration(from start: Date, to end: Date) -> String {
        let seconds = max(0, Int(end.timeIntervalSince(start)))
        if seconds < 60 { return "\(seconds) s" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(rest) min"
    }

    /// The duration of a run; a run that has not finished counts up to `now`.
    public static func duration(of run: AutomationRun, now: Date = Date()) -> String {
        duration(from: run.started, to: run.finished ?? now)
    }

    /// "Next run in 25 min", "Next run in 3 h 10 min", or a weekday and time a day or more ahead.
    public static func nextRun(_ next: Date?, now: Date = Date(), enabled: Bool = true) -> String {
        guard enabled else { return "Off" }
        guard let next else { return "No next run" }
        let seconds = next.timeIntervalSince(now)
        if seconds < 60 { return "Next run in less than a minute" }
        if seconds < 86_400 { return "Next run in " + duration(from: now, to: next) }
        return "Next run " + next.formatted(.dateTime.weekday(.abbreviated).day().month().hour().minute())
    }

    /// Whether the trigger runs on `day` (1 = Monday); empty days mean every day.
    public static func runs(on day: Int, days: [Int]) -> Bool {
        days.isEmpty || days.contains(day)
    }

    /// The days after switching `day` on or off. All seven become `[]` (every day); the last day cannot be switched off.
    public static func toggling(_ day: Int, in days: [Int]) -> [Int] {
        var set = Set(days.isEmpty ? Array(1...7) : days)
        if set.contains(day) { set.remove(day) } else { set.insert(day) }
        if set.isEmpty { return days }
        return set.count == 7 ? [] : set.sorted()
    }

    /// The kind of trigger a schedule is.
    public static func kind(of schedule: Schedule) -> TriggerKind {
        schedule.everyMinutes == nil ? .daily : .repeating
    }

    /// The schedule switched to another kind, keeping days and hours.
    public static func switching(_ schedule: Schedule, to kind: TriggerKind) -> Schedule {
        var schedule = schedule
        switch kind {
        case .daily:
            schedule.everyMinutes = nil
            if schedule.at == nil { schedule.at = (8, 0) }
        case .repeating:
            if schedule.everyMinutes == nil { schedule.everyMinutes = 30 }
            schedule.at = nil
        }
        return schedule
    }

    /// The interval choices, with the current one included if it is not a standard choice.
    public static func intervalChoices(current: Int?) -> [Int] {
        guard let current, !intervals.contains(current) else { return intervals }
        return (intervals + [current]).sorted()
    }

    /// "15 min", "1 h", "2 h".
    public static func intervalText(_ minutes: Int) -> String {
        minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes) min"
    }

    /// Runs newest first.
    public static func newestFirst(_ runs: [AutomationRun]) -> [AutomationRun] {
        runs.sorted { $0.started > $1.started }
    }

    /// The result as rendered Markdown (inline, keeping line breaks); plain text if it does not parse.
    public static func markdown(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }

    /// A time of day as a date today, for a time picker.
    static func date(for time: (hour: Int, minute: Int), calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: Date()) ?? Date()
    }

    /// The time of day of a date from a time picker.
    static func time(of date: Date, calendar: Calendar = .current) -> (hour: Int, minute: Int) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0, parts.minute ?? 0)
    }
}

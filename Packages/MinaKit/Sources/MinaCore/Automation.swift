import Foundation

/// An automation: a trigger that runs a task (`specs/file_formats.md` §8). The task holds prompt and context.
public struct Automation: Identifiable, Hashable, Sendable {
    public var id: ItemID
    public var title: String
    public var task: ItemID
    public var schedule: Schedule
    public var enabled: Bool
    /// Its latest result shows on top of *Today* (the AI briefing, `specs/projectidea.md` §5.9).
    public var briefing: Bool

    public init(
        id: ItemID = .random(), title: String, task: ItemID, schedule: Schedule, enabled: Bool = true,
        briefing: Bool = false
    ) {
        self.id = id
        self.title = title
        self.task = task
        self.schedule = schedule
        self.enabled = enabled
        self.briefing = briefing
    }
}

/// When an automation runs: on given weekdays at a time, or every N minutes within working hours.
public struct Schedule: Hashable, Sendable {
    /// Weekdays 1 (Monday) … 7 (Sunday); empty means every day.
    public var days: [Int]
    /// Time of day for daily runs (`08:00`).
    public var at: (hour: Int, minute: Int)?
    /// Interval in minutes for repeating runs (`every: 30m`), between `from` and `until`.
    public var everyMinutes: Int?
    public var from: (hour: Int, minute: Int)
    public var until: (hour: Int, minute: Int)

    public init(
        days: [Int] = [], at: (hour: Int, minute: Int)? = nil, everyMinutes: Int? = nil,
        from: (hour: Int, minute: Int) = (8, 0),
        until: (hour: Int, minute: Int) = (18, 0)
    ) {
        self.days = days
        self.at = at
        self.everyMinutes = everyMinutes
        self.from = from
        self.until = until
    }

    public static func == (lhs: Schedule, rhs: Schedule) -> Bool {
        lhs.days == rhs.days && lhs.at?.hour == rhs.at?.hour && lhs.at?.minute == rhs.at?.minute
            && lhs.everyMinutes == rhs.everyMinutes
            && lhs.from == rhs.from && lhs.until == rhs.until
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(days)
        hasher.combine(at?.hour)
        hasher.combine(at?.minute)
        hasher.combine(everyMinutes)
    }

    /// The first run strictly after `date`.
    public func next(after date: Date, calendar: Calendar = .current) -> Date? {
        var day = calendar.startOfDay(for: date)
        for _ in 0..<15 {
            if runsOn(day, calendar) {
                for time in times(on: day, calendar) where time > date { return time }
            }
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else { return nil }
            day = nextDay
        }
        return nil
    }

    /// The latest run time at or before `date` (to catch up a run missed while the Mac slept).
    public func previous(before date: Date, calendar: Calendar = .current) -> Date? {
        var day = calendar.startOfDay(for: date)
        for _ in 0..<15 {
            if runsOn(day, calendar) {
                for time in times(on: day, calendar).reversed() where time <= date { return time }
            }
            guard let previousDay = calendar.date(byAdding: .day, value: -1, to: day) else { return nil }
            day = previousDay
        }
        return nil
    }

    /// A short description: "Weekdays at 08:00", "Every 30 min, 08:00–18:00".
    public var summary: String {
        let dayText: String
        switch days.sorted() {
        case []: dayText = "Every day"
        case [1, 2, 3, 4, 5]: dayText = "Weekdays"
        case let list:
            dayText = list.map { RepeatRule.weekdayNames[max(0, min(6, $0 - 1))].capitalized }.joined(separator: ", ")
        }
        if let everyMinutes {
            return "\(dayText), every \(everyMinutes) min, \(Self.clock(from))–\(Self.clock(until))"
        }
        return "\(dayText) at \(Self.clock(at ?? (8, 0)))"
    }

    public static func clock(_ time: (hour: Int, minute: Int)) -> String {
        String(format: "%02d:%02d", time.hour, time.minute)
    }

    private func runsOn(_ day: Date, _ calendar: Calendar) -> Bool {
        guard !days.isEmpty else { return true }
        let weekday = calendar.component(.weekday, from: day)
        return days.contains(weekday == 1 ? 7 : weekday - 1)
    }

    private func times(on day: Date, _ calendar: Calendar) -> [Date] {
        if let everyMinutes, everyMinutes > 0 {
            guard let start = calendar.date(bySettingHour: from.hour, minute: from.minute, second: 0, of: day),
                let end = calendar.date(bySettingHour: until.hour, minute: until.minute, second: 0, of: day)
            else { return [] }
            return stride(
                from: start.timeIntervalSince1970, through: end.timeIntervalSince1970, by: Double(everyMinutes * 60)
            )
            .map(Date.init(timeIntervalSince1970:))
        }
        let time = at ?? (8, 0)
        return calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day).map { [$0] } ?? []
    }
}

/// One run of an automation (`hosts/<id>/runs/<run-id>.md`).
public struct AutomationRun: Identifiable, Hashable, Sendable {
    public var id: String
    public var automation: ItemID
    public var task: ItemID
    public var started: Date
    public var finished: Date?
    public var state: SessionState
    /// Claude Code's session id, to continue the run as an interactive session.
    public var session: String?
    /// The result for review (Markdown).
    public var result: String
    /// The host that ran it (its folder under `hosts/`).
    public var host: String?
    /// The agent's process id while it runs, so the app can stop a run the helper started.
    public var pid: Int32?
    /// The folder the agent worked in, so "Continue as Session" resumes there (Claude Code keeps sessions per folder).
    public var directory: String?

    public init(
        id: String, automation: ItemID, task: ItemID, started: Date, finished: Date? = nil,
        state: SessionState = .running,
        session: String? = nil, result: String = "", host: String? = nil, pid: Int32? = nil
    ) {
        self.host = host
        self.pid = pid
        self.id = id
        self.automation = automation
        self.task = task
        self.started = started
        self.finished = finished
        self.state = state
        self.session = session
        self.result = result
    }

    /// The run file's id: date, time and automation (`2026-12-11-0800-r5j8d2nw`).
    public static func makeID(automation: ItemID, at date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return String(
            format: "%04d-%02d-%02d-%02d%02d-%@", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0, parts.hour ?? 0,
            parts.minute ?? 0,
            automation.rawValue)
    }
}

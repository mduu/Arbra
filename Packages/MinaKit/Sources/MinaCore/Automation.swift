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

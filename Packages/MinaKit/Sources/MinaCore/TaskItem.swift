import Foundation

/// A task: one Markdown file (`specs/file_formats.md` §4). The body holds the notes; top-level checkboxes are steps.
public struct TaskItem: Identifiable, Hashable, Sendable {
    public var id: ItemID
    public var title: String
    public var created: Date
    public var start: DateValue?
    public var due: DateValue?
    public var flagged: Bool
    public var tags: [String]
    /// Position in the list as a fractional index (`FractionalIndex`).
    public var order: String?
    /// The task may be picked up by the host of its context.
    public var run: Bool
    /// When it was ticked off; nil while open.
    public var done: Date?
    public var reminders: [Reminder]
    public var estimate: Effort?
    public var repeatRule: RepeatRule?
    /// When a recurring task was last ticked off.
    public var lastDone: Date?
    /// Set when the task is a meeting note.
    public var meeting: MeetingLink?
    /// Contexts added to and removed from the list's.
    public var contexts: ContextChoice
    /// Where the task came from, if from outside (`source.key` is unique, `source.url` opens it).
    public var source: TaskSource?
    /// The Markdown body: notes and steps.
    public var body: String
    /// Whether its sessions start with Claude Code's Remote Control; nil inherits from list, group and settings.
    public var remoteControl: Bool?

    public init(
        id: ItemID = .random(), title: String, created: Date = Date(), start: DateValue? = nil, due: DateValue? = nil,
        flagged: Bool = false, tags: [String] = [], order: String? = nil, run: Bool = false, done: Date? = nil,
        reminders: [Reminder] = [], estimate: Effort? = nil, repeatRule: RepeatRule? = nil, lastDone: Date? = nil,
        meeting: MeetingLink? = nil, contexts: ContextChoice = ContextChoice(), source: TaskSource? = nil,
        body: String = ""
    ) {
        self.id = id
        self.title = title
        self.created = created
        self.start = start
        self.due = due
        self.flagged = flagged
        self.tags = tags
        self.order = order
        self.run = run
        self.done = done
        self.reminders = reminders
        self.estimate = estimate
        self.repeatRule = repeatRule
        self.lastDone = lastDone
        self.meeting = meeting
        self.contexts = contexts
        self.source = source
        self.body = body
    }

    public var isDone: Bool { done != nil }

    /// Ticks the task off. A recurring task moves to its next date instead (start and due keep their distance,
    /// steps are unticked); past its `until`, it is done like any task.
    public func completing(at now: Date, calendar: Calendar = .current) -> TaskItem {
        var task = self
        guard let rule = repeatRule else {
            task.done = now
            return task
        }
        let anchorValue = due ?? start
        let reference: Date
        switch rule.from {
        case .due: reference = anchorValue?.date(in: calendar) ?? now
        case .done: reference = anchorValue?.hasTime == true ? Self.moving(now, toTimeOf: anchorValue, calendar) : now
        }
        guard let next = rule.next(after: reference, calendar: calendar) else {
            task.done = now
            return task
        }
        if let until = rule.until, calendar.startOfDay(for: next) > until.date(in: calendar) {
            task.done = now
            return task
        }
        let shift = next.timeIntervalSince(anchorValue?.date(in: calendar) ?? reference)
        task.due = due.map { Self.shifted($0, by: shift, calendar) }
        task.start = start.map { Self.shifted($0, by: shift, calendar) }
        if anchorValue == nil { task.due = .day(of: next, in: calendar) }
        task.reminders = reminders.map { reminder in
            if case .at(let date) = reminder { return .at(Self.shifted(date, by: shift, calendar)) }
            return reminder
        }
        task.lastDone = now
        task.done = nil
        for step in task.steps where step.isDone {
            task.body = Step.setting(false, line: step.line, in: task.body)
        }
        return task
    }

    private static func shifted(_ value: DateValue, by seconds: TimeInterval, _ calendar: Calendar) -> DateValue {
        switch value {
        case .moment(let date): return .moment(date.addingTimeInterval(seconds))
        case .day: return .day(of: value.date(in: calendar).addingTimeInterval(seconds + 3600 * 12), in: calendar)
        }
    }

    private static func moving(_ date: Date, toTimeOf value: DateValue?, _ calendar: Calendar) -> Date {
        guard let value, value.hasTime else { return date }
        let time = calendar.dateComponents([.hour, .minute], from: value.date(in: calendar))
        return calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: 0, of: date) ?? date
    }

    /// The top-level checkbox items of the body, in order.
    public var steps: [Step] { Step.parse(body) }
}

/// A step: a top-level checkbox line (`- [ ]` or `- [x]`) in a task's body.
public struct Step: Hashable, Sendable {
    public var text: String
    public var isDone: Bool
    /// Index of the line in the body.
    public var line: Int

    public init(text: String, isDone: Bool, line: Int) {
        self.text = text
        self.isDone = isDone
        self.line = line
    }

    /// Finds the top-level checkbox lines (no indentation) of a Markdown body.
    public static func parse(_ body: String) -> [Step] {
        body.split(separator: "\n", omittingEmptySubsequences: false).enumerated().compactMap { index, line in
            guard let (done, text) = checkbox(String(line)) else { return nil }
            return Step(text: text, isDone: done, line: index)
        }
    }

    /// Returns the body with the step on `line` ticked or unticked; other lines stay byte for byte.
    public static func setting(_ isDone: Bool, line: Int, in body: String) -> String {
        var lines = body.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard lines.indices.contains(line), checkbox(lines[line]) != nil else { return body }
        let marker = isDone ? "[x]" : "[ ]"
        let current = lines[line]
        if let range = current.range(of: "[ ]") ?? current.range(of: "[x]") ?? current.range(of: "[X]") {
            lines[line] = current.replacingCharacters(in: range, with: marker)
        }
        return lines.joined(separator: "\n")
    }

    private static func checkbox(_ line: String) -> (Bool, String)? {
        for bullet in ["- ", "* ", "+ "] where line.hasPrefix(bullet) {
            let rest = line.dropFirst(bullet.count)
            for (marker, done) in [("[ ] ", false), ("[x] ", true), ("[X] ", true)] where rest.hasPrefix(marker) {
                return (done, String(rest.dropFirst(marker.count)))
            }
        }
        return nil
    }
}

/// The outside item a task came from (`specs/file_formats.md` §4): a Teams message, an alert…
public struct TaskSource: Hashable, Sendable {
    public var key: String
    public var url: String?

    public init(key: String, url: String? = nil) {
        self.key = key
        self.url = url
    }
}

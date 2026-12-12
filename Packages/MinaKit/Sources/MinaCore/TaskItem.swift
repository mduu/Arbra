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
    /// The Markdown body: notes and steps.
    public var body: String

    public init(
        id: ItemID = .random(), title: String, created: Date = Date(), start: DateValue? = nil, due: DateValue? = nil,
        flagged: Bool = false, tags: [String] = [], order: String? = nil, run: Bool = false, done: Date? = nil,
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
        self.body = body
    }

    public var isDone: Bool { done != nil }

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

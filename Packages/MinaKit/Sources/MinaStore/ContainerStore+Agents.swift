import Foundation
import MinaCore

/// What agents may write (`specs/file_formats.md` §1, §9): proposals in this host's files, never the task's own file;
/// knowledge only as proposals; new tasks as new files.
extension ContainerStore {
    /// The task created from an outside item with this source key, if any (idempotent `task_add`).
    public func task(withSourceKey key: String) -> TaskItem? {
        snapshot.allTasks.first { $0.source?.key == key }
    }

    /// Adds a task from an outside item unless one with the same source key exists, in one step of the actor, so two
    /// calls with the same key cannot both add one. Returns the task and whether it existed already.
    public func addTask(
        title: String, to list: ListRef, source: TaskSource, configure: (inout TaskItem) -> Void = { _ in }
    ) throws -> (task: TaskItem, existed: Bool) {
        if let existing = task(withSourceKey: source.key) { return (existing, true) }
        let task = try addTask(title: title, to: list) { task in
            task.source = source
            configure(&task)
        }
        return (task, false)
    }

    /// Appends text under a heading (`## Proposed steps`, `## Notes`) of the task's status file on this host.
    public func appendToStatus(hostID: String, taskID: ItemID, heading: String, text: String) throws {
        var document = try statusDocument(hostID: hostID, taskID: taskID)
        document.body = Self.appending(text, under: heading, to: document.body)
        try write(document, to: layout.statusFile(hostID, taskID))
    }

    /// Sets a key of the task's status file on this host (`pull-request`, `proposed-estimate`, `question`, `state`).
    public func setStatusValue(hostID: String, taskID: ItemID, key: String, value: String?) throws {
        var document = try statusDocument(hostID: hostID, taskID: taskID)
        document.set(key, value)
        document.set("updated", plain: DateValue.moment(Self.now()).text())
        try write(document, to: layout.statusFile(hostID, taskID))
    }

    /// The agent content of a task's status file on this host (its body), for showing with the AI accent.
    public func statusBody(hostID: String, taskID: ItemID) -> String {
        (try? statusDocument(hostID: hostID, taskID: taskID).body) ?? ""
    }

    private func statusDocument(hostID: String, taskID: ItemID) throws -> MarkdownDocument {
        let file = layout.statusFile(hostID, taskID)
        if let cached = documents[file] { return cached }
        guard fileSystem.exists(file) else {
            var document = MarkdownDocument()
            document.set("task", taskID.rawValue)
            return document
        }
        return try MarkdownDocument(parsing: String(decoding: fileSystem.read(file), as: UTF8.self))
    }

    /// The body with `text` added under `## heading`, creating the heading at the end if missing.
    static func appending(_ text: String, under heading: String, to body: String) -> String {
        let marker = "## " + heading
        let addition = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let range = body.range(of: marker) else {
            let separator = body.isEmpty || body.hasSuffix("\n\n") ? "" : (body.hasSuffix("\n") ? "\n" : "\n\n")
            return body + separator + marker + "\n\n" + addition + "\n"
        }
        let afterHeading = body[range.upperBound...]
        let nextHeading = afterHeading.range(of: "\n## ")?.lowerBound ?? body.endIndex
        var section = String(body[range.upperBound..<nextHeading])
        while section.hasSuffix("\n") { section.removeLast() }
        return String(body[..<range.upperBound]) + section + "\n" + addition + "\n" + String(body[nextHeading...])
    }

    /// Stores a knowledge proposal in this host's `proposals/` (accepted or dismissed by the user later).
    @discardableResult
    public func writeKnowledgeProposal(_ proposal: KnowledgeProposal, hostID: String) throws -> URL {
        let id = ItemID.random().rawValue
        let file = layout.hostFolder(hostID).appending(path: "proposals/\(id).md")
        var document = MarkdownDocument()
        document.set("topic", proposal.topicID.rawValue)
        document.set("kind", proposal.kind)
        document.set("title", proposal.title)
        document.set("summary", proposal.summary)
        document.set("source", proposal.source?.rawValue)
        document.set("date", plain: DateValue.day(of: Self.now()).text())
        document.body = proposal.text.hasSuffix("\n") ? proposal.text : proposal.text + "\n"
        try write(document, to: file)
        var stored = proposal
        stored.id = id
        stored.hostID = hostID
        stored.date = .day(of: Self.now())
        snapshot.proposals.append(stored)
        return file
    }

    /// The small key-value state of an automation on this host (`hosts/<id>/automations/<id>.md`).
    public func automationState(hostID: String, automationID: ItemID) -> [String: String] {
        let file = layout.hostFolder(hostID).appending(path: "automations/\(automationID.rawValue).md")
        guard let data = try? fileSystem.read(file),
            let document = try? MarkdownDocument(parsing: String(decoding: data, as: UTF8.self))
        else { return [:] }
        var state: [String: String] = [:]
        for (key, value) in document.frontmatter {
            if let key = key.string, key != "updated", let value = value.string { state[key] = value }
        }
        return state
    }

    public func setAutomationState(hostID: String, automationID: ItemID, key: String, value: String?) throws {
        let file = layout.hostFolder(hostID).appending(path: "automations/\(automationID.rawValue).md")
        var document =
            (try? MarkdownDocument(parsing: String(decoding: fileSystem.read(file), as: UTF8.self)))
            ?? MarkdownDocument()
        document.set(key, value)
        document.set("updated", plain: DateValue.moment(Self.now()).text())
        try write(document, to: file)
    }

    // MARK: Accepting proposals

    /// Moves the proposed steps into the task's own body (the user accepted them) and removes them from the status.
    public func acceptProposedSteps(hostID: String, taskID: ItemID) throws {
        guard var task = snapshot.task(taskID) else { throw StoreError.notFound(taskID) }
        var status = try statusDocument(hostID: hostID, taskID: taskID)
        let (steps, rest) = Self.removingSection("Proposed steps", from: status.body)
        guard !steps.isEmpty else { return }
        let separator = task.body.isEmpty || task.body.hasSuffix("\n") ? "" : "\n"
        task.body += separator + steps + "\n"
        try update(task)
        status.body = rest
        try write(status, to: layout.statusFile(hostID, taskID))
    }

    /// Takes the proposed estimate into the task.
    public func acceptProposedEstimate(hostID: String, taskID: ItemID) throws {
        guard var task = snapshot.task(taskID) else { throw StoreError.notFound(taskID) }
        var status = try statusDocument(hostID: hostID, taskID: taskID)
        guard let estimate = status.string("proposed-estimate").flatMap(Effort.init) else { return }
        task.estimate = estimate
        try update(task)
        status.set("proposed-estimate", nil)
        try write(status, to: layout.statusFile(hostID, taskID))
    }

    /// Dismisses a section of agent content (for example the notes once read).
    public func dismissStatusSection(_ heading: String, hostID: String, taskID: ItemID) throws {
        var status = try statusDocument(hostID: hostID, taskID: taskID)
        status.body = Self.removingSection(heading, from: status.body).rest
        try write(status, to: layout.statusFile(hostID, taskID))
    }

    /// Splits `## heading` and its text out of a body: (section text without the heading, the rest).
    public static func removingSection(_ heading: String, from body: String) -> (section: String, rest: String) {
        guard let range = body.range(of: "## " + heading) else { return ("", body) }
        let after = body[range.upperBound...]
        let end = after.range(of: "\n## ")?.lowerBound ?? body.endIndex
        let section = String(body[range.upperBound..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        var rest = String(body[..<range.lowerBound]) + String(body[end...]).drop { $0 == "\n" }
        while rest.hasPrefix("\n") { rest.removeFirst() }
        return (section, rest)
    }
}

/// Knowledge an agent proposes (`hosts/<id>/proposals/`): a page, a change or a memory entry.
public struct KnowledgeProposal: Identifiable, Hashable, Sendable {
    /// The proposal file's name without `.md` (empty until it is written).
    public var id: String = ""
    /// The host whose agent proposed it.
    public var hostID: String = ""
    public var date: DateValue?
    public var topicID: ItemID
    /// `page`, `change` or `memory`.
    public var kind: String
    public var title: String
    public var summary: String?
    public var text: String
    public var source: ItemID?

    public init(topicID: ItemID, kind: String, title: String, summary: String?, text: String, source: ItemID?) {
        self.topicID = topicID
        self.kind = kind
        self.title = title
        self.summary = summary
        self.text = text
        self.source = source
    }
}

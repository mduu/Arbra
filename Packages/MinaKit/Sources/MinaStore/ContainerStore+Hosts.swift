import Foundation
import MinaCore

/// The state of a task on a host, as that host wrote it (`hosts/<id>/status/<task>.md`, `specs/file_formats.md` §9).
public struct HostStatus: Hashable, Sendable {
    public var taskID: ItemID
    public var hostID: String
    public var state: SessionState
    public var updated: Date
    public var session: String?
    public var question: String?
    /// What agents added (the body): proposed steps and notes, shown with the AI accent.
    public var body: String = ""
    public var pullRequest: String?
    public var proposedEstimate: String?

    public init(
        taskID: ItemID, hostID: String, state: SessionState, updated: Date, session: String? = nil,
        question: String? = nil
    ) {
        self.taskID = taskID
        self.hostID = hostID
        self.state = state
        self.updated = updated
        self.session = session
        self.question = question
    }
}

extension ContainerStore {
    /// Writes the state of a task on this host. Only this host writes its folder; the body (agents' proposals) stays.
    public func writeStatus(hostID: String, record: SessionRecord, title: String? = nil) throws {
        let file = layout.statusFile(hostID, record.taskID)
        var document =
            documents[file] ?? (try? MarkdownDocument(parsing: String(decoding: fileSystem.read(file), as: UTF8.self)))
            ?? MarkdownDocument()
        document.set("task", record.taskID.rawValue)
        document.set("state", record.state.rawValue)
        document.set("updated", plain: DateValue.moment(record.updated).text())
        document.set("session", record.agentSessionID)
        document.set("question", record.question)
        document.set("title", title)
        try write(document, to: file)
        snapshot.statuses[record.taskID] = HostStatus(
            taskID: record.taskID, hostID: hostID, state: record.state, updated: record.updated,
            session: record.agentSessionID,
            question: record.question)
    }

    /// Reads the status files of every host: the newest state per task wins.
    func loadStatuses(into next: inout Snapshot) throws {
        for host in try fileSystem.contents(of: layout.hosts) where fileSystem.isDirectory(host) {
            let hostID = host.lastPathComponent
            for file in try markdownFiles(in: layout.statusFolder(hostID)) {
                guard let document = read(file, into: &next), let taskID = document.string("task").flatMap(ItemID.init),
                    let state = document.string("state").flatMap(SessionState.init(rawValue:))
                else { continue }
                var status = HostStatus(
                    taskID: taskID, hostID: hostID, state: state,
                    updated: document.string("updated").flatMap(DateValue.init)?.date() ?? .distantPast,
                    session: document.string("session"), question: document.string("question"))
                status.body = document.body
                status.pullRequest = document.string("pull-request")
                status.proposedEstimate = document.string("proposed-estimate")
                if let existing = next.statuses[taskID], existing.updated > status.updated { continue }
                next.statuses[taskID] = status
            }
        }
    }
}

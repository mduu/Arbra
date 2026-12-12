import Foundation
import MinaCore
import Yams

/// Automations and their runs (`specs/file_formats.md` §8, §9).
enum AutomationCodec {
    static func decode(_ document: MarkdownDocument) -> Automation? {
        guard let id = document.string("id").flatMap(ItemID.init),
            let task = document.string("task").flatMap(ItemID.init),
            let trigger = document.frontmatter["trigger"]?.mapping?["schedule"]?.mapping
        else { return nil }
        let days =
            trigger["days"]?.sequence?.compactMap { node in
                node.string.flatMap { RepeatRule.weekdayNames.firstIndex(of: $0.lowercased()) }.map { $0 + 1 }
            } ?? []
        let schedule = Schedule(
            days: days, at: trigger["at"]?.string.flatMap(clock),
            everyMinutes: trigger["every"]?.string.flatMap(Effort.init)?.minutes,
            from: trigger["from"]?.string.flatMap(clock) ?? (8, 0),
            until: trigger["until"]?.string.flatMap(clock) ?? (18, 0))
        return Automation(
            id: id, title: document.string("title") ?? "Automation", task: task, schedule: schedule,
            enabled: document.bool("enabled") ?? true, briefing: document.bool("briefing") ?? false)
    }

    static func encode(_ automation: Automation, into document: MarkdownDocument = MarkdownDocument())
        -> MarkdownDocument
    {
        var document = document
        document.set("id", automation.id.rawValue)
        document.set("title", automation.title)
        document.set("task", automation.task.rawValue)
        if decode(document)?.schedule != automation.schedule {
            let schedule = automation.schedule
            var pairs: [(Node, Node)] = []
            if !schedule.days.isEmpty {
                let names = schedule.days.map { Node(RepeatRule.weekdayNames[max(0, min(6, $0 - 1))]) }
                pairs.append((Node("days"), .sequence(Node.Sequence(names, .implicit, .flow))))
            }
            if let every = schedule.everyMinutes {
                pairs.append((Node("every"), Node("\(every)m")))
                pairs.append((Node("from"), Node.scalar(Schedule.clock(schedule.from).represented())))
                pairs.append((Node("until"), Node.scalar(Schedule.clock(schedule.until).represented())))
            } else {
                pairs.append((Node("at"), Node.scalar(Schedule.clock(schedule.at ?? (8, 0)).represented())))
            }
            document.frontmatter["trigger"] = .mapping(
                Node.Mapping([(Node("schedule"), .mapping(Node.Mapping(pairs)))]))
        }
        document.set("enabled", bool: automation.enabled)
        document.set("briefing", bool: automation.briefing ? true : nil)
        return document
    }

    static func clock(_ text: String) -> (hour: Int, minute: Int)? {
        let parts = text.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else { return nil }
        return (parts[0], parts[1])
    }
}

extension ContainerStore {
    /// Reads only automations and runs: the helper's cheap check every minute, without reading every task.
    public func loadAutomationsOnly() throws -> Snapshot {
        var next = Snapshot()
        try loadAutomations(into: &next)
        return next
    }

    func loadAutomations(into next: inout Snapshot) throws {
        for file in try markdownFiles(in: layout.automations) {
            guard let document = read(file, into: &next) else { continue }
            if let automation = AutomationCodec.decode(document) {
                next.automations.append(automation)
                automationFiles[automation.id] = file
            } else {
                next.problems[file] = "The automation has no valid id, task or schedule."
            }
        }
        next.automations.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        for host in try fileSystem.contents(of: layout.hosts) where fileSystem.isDirectory(host) {
            for file in try markdownFiles(in: host.appending(path: "runs", directoryHint: .isDirectory)) {
                guard let document = read(file, into: &next),
                    var run = Self.decodeRun(document, id: file.deletingPathExtension().lastPathComponent)
                else { continue }
                run.host = host.lastPathComponent
                next.runs.append(run)
            }
        }
        next.runs.sort { $0.started > $1.started }
    }

    static func decodeRun(_ document: MarkdownDocument, id: String) -> AutomationRun? {
        guard let automation = document.string("automation").flatMap(ItemID.init),
            let task = document.string("task").flatMap(ItemID.init),
            let started = document.string("started").flatMap(DateValue.init)?.date()
        else { return nil }
        var run = AutomationRun(
            id: id, automation: automation, task: task, started: started,
            finished: document.string("finished").flatMap(DateValue.init)?.date(),
            state: document.string("state").flatMap(SessionState.init(rawValue:)) ?? .failed,
            session: document.string("session"),
            result: document.body, pid: document.string("pid").flatMap { Int32($0) })
        run.directory = document.string("directory")
        return run
    }

    @discardableResult
    public func addAutomation(title: String, task: ItemID, schedule: Schedule, briefing: Bool = false) throws
        -> Automation
    {
        let automation = Automation(title: title, task: task, schedule: schedule, briefing: briefing)
        let file = layout.automations.appending(path: Slug.fileName(title: title, id: automation.id))
        try write(AutomationCodec.encode(automation), to: file)
        automationFiles[automation.id] = file
        snapshot.automations.append(automation)
        return automation
    }

    public func update(_ automation: Automation) throws {
        guard let file = automationFiles[automation.id] else { throw StoreError.notFound(automation.id) }
        try write(AutomationCodec.encode(automation, into: documents[file] ?? MarkdownDocument()), to: file)
        snapshot.automations = snapshot.automations.map { $0.id == automation.id ? automation : $0 }
    }

    public func deleteAutomation(_ id: ItemID) throws {
        guard let file = automationFiles[id] else { throw StoreError.notFound(id) }
        try fileSystem.remove(file)
        automationFiles[id] = nil
        snapshot.automations.removeAll { $0.id == id }
    }

    /// Writes a run's file on this host (only this host writes its runs).
    public func writeRun(_ run: AutomationRun, hostID: String) throws {
        let file = layout.hostFolder(hostID).appending(path: "runs/\(run.id).md")
        var document = MarkdownDocument()
        document.set("automation", run.automation.rawValue)
        document.set("task", run.task.rawValue)
        document.set("started", plain: DateValue.moment(run.started).text())
        document.set("finished", plain: run.finished.map { DateValue.moment($0).text() })
        document.set("state", run.state.rawValue)
        document.set("session", run.session)
        document.set("pid", plain: run.state == .running ? run.pid.map(String.init) : nil)
        document.set("directory", run.directory)
        document.body = run.result.isEmpty || run.result.hasSuffix("\n") ? run.result : run.result + "\n"
        try write(document, to: file)
        var stored = run
        stored.host = hostID
        snapshot.runs.removeAll { $0.id == run.id }
        snapshot.runs.insert(stored, at: 0)
    }
}

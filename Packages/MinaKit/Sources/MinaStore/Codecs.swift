import Foundation
import MinaCore
import Yams

/// Maps documents to the domain models and back (`specs/file_formats.md` §3–§5).
///
/// Encoding updates only the keys Mina knows into an existing document, so unknown keys and their order survive.
enum TaskCodec {
    static func decode(_ document: MarkdownDocument) -> TaskItem? {
        guard let id = document.string("id").flatMap(ItemID.init), let title = document.string("title") else {
            return nil
        }
        var task = TaskItem(
            id: id,
            title: title,
            created: document.string("created").flatMap(DateValue.init).map { $0.date() } ?? .distantPast,
            start: document.string("start").flatMap(DateValue.init),
            due: document.string("due").flatMap(DateValue.init),
            flagged: document.bool("flagged") ?? false,
            tags: document.strings("tags"),
            order: document.string("order"),
            run: document.bool("run") ?? false,
            done: document.string("done").flatMap(DateValue.init).map { $0.date() },
            reminders: document.strings("remind").compactMap(Reminder.init),
            estimate: document.string("estimate").flatMap(Effort.init),
            repeatRule: decodeRepeat(document.frontmatter["repeat"]),
            lastDone: document.string("last-done").flatMap(DateValue.init).map { $0.date() },
            meeting: decodeMeeting(document.frontmatter["meeting"]),
            contexts: ContextChoice(
                added: document.strings("contexts").compactMap(ItemID.init),
                removed: document.strings("contexts-removed").compactMap(ItemID.init)),
            source: document.frontmatter["source"]?.mapping.flatMap { mapping in
                mapping["key"]?.string.map { TaskSource(key: $0, url: mapping["url"]?.string) }
            },
            body: document.body)
        task.remoteControl = document.bool("remote-control")
        return task
    }

    static func encode(_ task: TaskItem, into document: MarkdownDocument = MarkdownDocument()) -> MarkdownDocument {
        var document = document
        document.set("id", task.id.rawValue)
        document.set("title", task.title)
        // A file without `created` decodes as distantPast; that placeholder is never written into the user's file.
        if task.created != .distantPast,
            document.string("created").flatMap(DateValue.init).map({ $0.date() }) != task.created
        {
            document.set("created", plain: DateValue.moment(task.created).text())
        }
        setDate(&document, "start", task.start)
        setDate(&document, "due", task.due)
        document.set("flagged", bool: task.flagged ? true : nil)
        document.set("tags", strings: task.tags)
        document.set("order", task.order)
        document.set("run", bool: task.run ? true : nil)
        if let done = task.done {
            if document.string("done").flatMap(DateValue.init).map({ $0.date() }) != done {
                document.set("done", plain: DateValue.moment(done).text())
            }
        } else {
            document.set("done", nil)
        }
        if task.reminders.map(\.text) != document.strings("remind").compactMap(Reminder.init).map(\.text) {
            document.set("remind", strings: task.reminders.map(\.text))
        }
        if document.string("estimate").flatMap(Effort.init) != task.estimate {
            document.set("estimate", plain: task.estimate?.text)
        }
        if decodeRepeat(document.frontmatter["repeat"]) != task.repeatRule {
            document.frontmatter["repeat"] = task.repeatRule.map(encodeRepeat)
        }
        if document.string("last-done").flatMap(DateValue.init).map({ $0.date() }) != task.lastDone {
            document.set("last-done", plain: task.lastDone.map { DateValue.moment($0).text() })
        }
        document.set("contexts", strings: task.contexts.added.map(\.rawValue))
        document.set("contexts-removed", strings: task.contexts.removed.map(\.rawValue))
        document.set("remote-control", bool: task.remoteControl)
        if let source = task.source, document.frontmatter["source"]?.mapping?["key"]?.string != source.key {
            var pairs: [(Node, Node)] = [(Node("key"), Node.scalar(source.key.represented()))]
            if let url = source.url { pairs.append((Node("url"), Node.scalar(url.represented()))) }
            document.frontmatter["source"] = .mapping(Node.Mapping(pairs))
        }
        if decodeMeeting(document.frontmatter["meeting"]) != task.meeting {
            document.frontmatter["meeting"] = task.meeting.map(encodeMeeting)
        }
        document.body = task.body
        return document
    }

    static func decodeMeeting(_ node: Node?) -> MeetingLink? {
        guard let mapping = node?.mapping, let event = mapping["event"]?.string,
            let at = mapping["at"]?.string.flatMap(DateValue.init)
        else { return nil }
        return MeetingLink(
            event: event, at: at.date(), title: mapping["title"]?.string ?? "", series: mapping["series"]?.bool ?? false
        )
    }

    static func encodeMeeting(_ link: MeetingLink) -> Node {
        var pairs: [(Node, Node)] = [
            (Node("event"), Node.scalar(link.event.represented())),
            (Node("at"), Node(DateValue.moment(link.at).text())),
            (Node("title"), Node.scalar(link.title.represented())),
        ]
        if link.series { pairs.append((Node("series"), Node("true"))) }
        return .mapping(Node.Mapping(pairs))
    }

    static func decodeRepeat(_ node: Node?) -> RepeatRule? {
        guard let mapping = node?.mapping, let every = mapping["every"]?.string,
            let (count, unit) = RepeatRule.parseEvery(every)
        else { return nil }
        let on: [Int] =
            mapping["on"]?.sequence?.compactMap { item in
                if let text = item.string, let index = RepeatRule.weekdayNames.firstIndex(of: text.lowercased()) {
                    return index + 1
                }
                return item.int
            } ?? []
        return RepeatRule(
            count: count, unit: unit, on: on,
            from: mapping["from"]?.string.flatMap(RepeatRule.Anchor.init) ?? .due,
            until: mapping["until"]?.string.flatMap(DateValue.init))
    }

    static func encodeRepeat(_ rule: RepeatRule) -> Node {
        var pairs: [(Node, Node)] = [(Node("every"), Node(rule.everyText))]
        if !rule.on.isEmpty {
            let items = rule.on.map { day in
                rule.unit == .week && (1...7).contains(day) ? Node(RepeatRule.weekdayNames[day - 1]) : Node(String(day))
            }
            pairs.append((Node("on"), Node.sequence(Node.Sequence(items, .implicit, .flow))))
        }
        pairs.append((Node("from"), Node(rule.from.rawValue)))
        if let until = rule.until { pairs.append((Node("until"), Node(until.text()))) }
        return .mapping(Node.Mapping(pairs))
    }

    private static func setDate(_ document: inout MarkdownDocument, _ key: String, _ value: DateValue?) {
        guard let value else {
            document.set(key, nil)
            return
        }
        // Keep the written text if it means the same (for example another time zone offset).
        if document.string(key).flatMap(DateValue.init) != value {
            document.set(key, plain: value.text())
        }
    }
}

enum ListCodec {
    static func decode(_ document: MarkdownDocument, folder: String) -> TaskList? {
        guard let id = document.string("id").flatMap(ItemID.init) else { return nil }
        var list = TaskList(
            id: id, title: document.string("title") ?? folder, group: document.string("group").flatMap(ItemID.init),
            order: document.string("order"), folder: folder, body: document.body,
            contexts: ContextChoice(
                added: document.strings("contexts").compactMap(ItemID.init),
                removed: document.strings("contexts-removed").compactMap(ItemID.init)))
        list.remoteControl = document.bool("remote-control")
        return list
    }

    static func encode(_ list: TaskList, into document: MarkdownDocument = MarkdownDocument()) -> MarkdownDocument {
        var document = document
        document.set("id", list.id.rawValue)
        document.set("title", list.title)
        document.set("group", list.group?.rawValue)
        document.set("order", list.order)
        document.set("contexts", strings: list.contexts.added.map(\.rawValue))
        document.set("contexts-removed", strings: list.contexts.removed.map(\.rawValue))
        document.set("remote-control", bool: list.remoteControl)
        document.body = list.body
        return document
    }
}

enum GroupCodec {
    static func decode(_ document: MarkdownDocument) -> ListGroup? {
        guard let id = document.string("id").flatMap(ItemID.init), let title = document.string("title") else {
            return nil
        }
        var group = ListGroup(
            id: id, title: title, order: document.string("order"),
            contexts: document.strings("contexts").compactMap(ItemID.init))
        group.remoteControl = document.bool("remote-control")
        return group
    }

    static func encode(_ group: ListGroup, into document: MarkdownDocument = MarkdownDocument()) -> MarkdownDocument {
        var document = document
        document.set("id", group.id.rawValue)
        document.set("title", group.title)
        document.set("order", group.order)
        document.set("contexts", strings: group.contexts.map(\.rawValue))
        document.set("remote-control", bool: group.remoteControl)
        return document
    }
}

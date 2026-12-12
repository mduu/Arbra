import Foundation
import MinaCore

/// Maps documents to the domain models and back (`specs/file_formats.md` §3–§5).
///
/// Encoding updates only the keys Mina knows into an existing document, so unknown keys and their order survive.
enum TaskCodec {
    static func decode(_ document: MarkdownDocument) -> TaskItem? {
        guard let id = document.string("id").flatMap(ItemID.init), let title = document.string("title") else {
            return nil
        }
        return TaskItem(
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
            body: document.body)
    }

    static func encode(_ task: TaskItem, into document: MarkdownDocument = MarkdownDocument()) -> MarkdownDocument {
        var document = document
        document.set("id", task.id.rawValue)
        document.set("title", task.title)
        if document.string("created").flatMap(DateValue.init).map({ $0.date() }) != task.created {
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
        document.body = task.body
        return document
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
        return TaskList(
            id: id, title: document.string("title") ?? folder, group: document.string("group").flatMap(ItemID.init),
            order: document.string("order"), folder: folder, body: document.body)
    }

    static func encode(_ list: TaskList, into document: MarkdownDocument = MarkdownDocument()) -> MarkdownDocument {
        var document = document
        document.set("id", list.id.rawValue)
        document.set("title", list.title)
        document.set("group", list.group?.rawValue)
        document.set("order", list.order)
        document.body = list.body
        return document
    }
}

enum GroupCodec {
    static func decode(_ document: MarkdownDocument) -> ListGroup? {
        guard let id = document.string("id").flatMap(ItemID.init), let title = document.string("title") else {
            return nil
        }
        return ListGroup(id: id, title: title, order: document.string("order"))
    }

    static func encode(_ group: ListGroup, into document: MarkdownDocument = MarkdownDocument()) -> MarkdownDocument {
        var document = document
        document.set("id", group.id.rawValue)
        document.set("title", group.title)
        document.set("order", group.order)
        return document
    }
}

import Foundation
import MinaCore
import Yams

/// Contexts, topics, pages and memory (`specs/file_formats.md` §6–7). Known keys only; unknown keys survive.
enum ContextCodec {
    static func decode(_ document: MarkdownDocument) -> ContextItem? {
        guard let id = document.string("id").flatMap(ItemID.init), let name = document.string("name") else {
            return nil
        }
        let run = document.frontmatter["run"]?.mapping
        return ContextItem(
            id: id, name: name, host: document.string("host"), local: document.bool("local") ?? false,
            run: RunSettings(
                allowed: run?["allowed"]?.bool ?? false, tools: run?["tools"]?.sequence?.compactMap(\.string) ?? [],
                mcp: run?["mcp"]?.sequence?.compactMap(\.string) ?? [], limitMinutes: run?["limit-minutes"]?.int),
            repositories: document.frontmatter["repositories"]?.sequence?.compactMap { node in
                guard let mapping = node.mapping else { return nil }
                return RepositoryRef(
                    github: mapping["github"]?.string, path: mapping["path"]?.string,
                    working: mapping["working"]?.bool ?? false)
            } ?? [],
            knowledge: document.strings("knowledge").compactMap(ItemID.init),
            documents: document.frontmatter["documents"]?.sequence?.compactMap {
                $0.mapping?["path"]?.string ?? $0.string
            } ?? [],
            body: document.body)
    }

    static func encode(_ context: ContextItem, into document: MarkdownDocument = MarkdownDocument()) -> MarkdownDocument
    {
        var document = document
        document.set("id", context.id.rawValue)
        document.set("name", context.name)
        document.set("host", context.host)
        document.set("local", bool: context.local ? true : nil)
        if decode(document)?.run != context.run {
            var pairs: [(Node, Node)] = [(Node("allowed"), Node(context.run.allowed ? "true" : "false"))]
            if !context.run.tools.isEmpty { pairs.append((Node("tools"), sequence(context.run.tools))) }
            if !context.run.mcp.isEmpty { pairs.append((Node("mcp"), sequence(context.run.mcp))) }
            if let limit = context.run.limitMinutes { pairs.append((Node("limit-minutes"), Node(String(limit)))) }
            document.frontmatter["run"] = .mapping(Node.Mapping(pairs))
        }
        if decode(document)?.repositories != context.repositories {
            document.frontmatter["repositories"] =
                context.repositories.isEmpty
                ? nil
                : .sequence(
                    Node.Sequence(
                        context.repositories.map { repository in
                            var pairs: [(Node, Node)] = []
                            if let github = repository.github { pairs.append((Node("github"), text(github))) }
                            if let path = repository.path { pairs.append((Node("path"), text(path))) }
                            if repository.working { pairs.append((Node("working"), Node("true"))) }
                            return .mapping(Node.Mapping(pairs))
                        }))
        }
        document.set("knowledge", strings: context.knowledge.map(\.rawValue))
        if decode(document)?.documents != context.documents {
            document.frontmatter["documents"] =
                context.documents.isEmpty
                ? nil
                : .sequence(
                    Node.Sequence(
                        context.documents.map { path in
                            .mapping(Node.Mapping([(Node("path"), text(path))]))
                        }))
        }
        document.body = context.body
        return document
    }

    static func text(_ value: String) -> Node { Node.scalar(value.represented()) }

    static func sequence(_ values: [String]) -> Node { .sequence(Node.Sequence(values.map(text))) }
}

enum KnowledgeCodec {
    static func decodeTopic(_ document: MarkdownDocument, folder: String) -> KnowledgeTopic? {
        guard let id = document.string("id").flatMap(ItemID.init) else { return nil }
        return KnowledgeTopic(
            id: id, title: document.string("title") ?? folder, summary: document.string("summary") ?? "",
            tags: document.strings("tags"), folder: folder)
    }

    static func encodeTopic(_ topic: KnowledgeTopic, into document: MarkdownDocument = MarkdownDocument())
        -> MarkdownDocument
    {
        var document = document
        document.set("id", topic.id.rawValue)
        document.set("title", topic.title)
        document.set("summary", topic.summary.isEmpty ? nil : topic.summary)
        document.set("tags", strings: topic.tags)
        return document
    }

    static func decodePage(_ document: MarkdownDocument, fileName: String) -> KnowledgePage {
        KnowledgePage(
            title: document.string("title") ?? fileName, summary: document.string("summary") ?? "",
            tags: document.strings("tags"),
            related: document.strings("related"), updated: document.string("updated").flatMap(DateValue.init),
            fileName: fileName,
            body: document.body)
    }

    static func encodePage(_ page: KnowledgePage, into document: MarkdownDocument = MarkdownDocument())
        -> MarkdownDocument
    {
        var document = document
        document.set("title", page.title)
        document.set("summary", page.summary.isEmpty ? nil : page.summary)
        document.set("tags", strings: page.tags)
        document.set("related", strings: page.related)
        document.set("updated", plain: page.updated?.text())
        document.body = page.body
        return document
    }

    static func decodeMemory(_ document: MarkdownDocument, fileName: String) -> MemoryEntry? {
        guard let date = document.string("date").flatMap(DateValue.init) else { return nil }
        return MemoryEntry(
            date: date, source: document.string("source").flatMap(ItemID.init),
            summary: document.string("summary") ?? "",
            fileName: fileName, body: document.body)
    }
}

import Foundation

/// A knowledge topic: a folder of small pages and a memory (`specs/file_formats.md` §7).
public struct KnowledgeTopic: Identifiable, Hashable, Sendable {
    public var id: ItemID
    public var title: String
    public var summary: String
    public var tags: [String]
    /// The folder name, set once.
    public var folder: String
    public var pages: [KnowledgePage]
    public var memory: [MemoryEntry]

    public init(
        id: ItemID = .random(), title: String, summary: String = "", tags: [String] = [], folder: String,
        pages: [KnowledgePage] = [], memory: [MemoryEntry] = []
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.tags = tags
        self.folder = folder
        self.pages = pages
        self.memory = memory
    }

    /// One line per page, built from the summaries (what a session sees first).
    public var index: String {
        pages.map { "- \($0.title) (\($0.fileName)): \($0.summary)" }.joined(separator: "\n")
    }
}

/// A page of a topic. Pages stay small (under 20 KB).
public struct KnowledgePage: Identifiable, Hashable, Sendable {
    public var title: String
    public var summary: String
    public var tags: [String]
    /// File names (without `.md`) of related pages.
    public var related: [String]
    public var updated: DateValue?
    /// The file name, set once.
    public var fileName: String
    public var body: String

    public init(
        title: String, summary: String = "", tags: [String] = [], related: [String] = [], updated: DateValue? = nil,
        fileName: String, body: String = ""
    ) {
        self.title = title
        self.summary = summary
        self.tags = tags
        self.related = related
        self.updated = updated
        self.fileName = fileName
        self.body = body
    }

    public var id: String { fileName }

    /// The recommended limit for a page.
    public static let maximumBytes = 20 * 1024

    public var isTooLarge: Bool { body.utf8.count > Self.maximumBytes }
}

/// A decision or insight from a session, with its date and source (`knowledge/<topic>/memory/`).
public struct MemoryEntry: Identifiable, Hashable, Sendable {
    public var date: DateValue
    /// The task it came from.
    public var source: ItemID?
    public var summary: String
    public var fileName: String
    public var body: String

    public init(date: DateValue, source: ItemID? = nil, summary: String, fileName: String, body: String = "") {
        self.date = date
        self.source = source
        self.summary = summary
        self.fileName = fileName
        self.body = body
    }

    public var id: String { fileName }
}

import Foundation
import MinaCore

/// What the knowledge outline can select. The `String` is the file name of a page or memory entry.
public enum KnowledgeSelection: Hashable, Sendable {
    case topic(ItemID)
    case page(ItemID, String)
    case memory(ItemID, String)
    /// The knowledge agents propose, waiting for the user.
    case proposals

    /// The topic the selection belongs to.
    public var topicID: ItemID? {
        switch self {
        case .topic(let id), .page(let id, _), .memory(let id, _): id
        case .proposals: nil
        }
    }
}

/// Pure texts and parsing behind the knowledge views.
enum KnowledgeText {
    /// Comma-separated values, trimmed, without empties and duplicates.
    static func list(_ text: String) -> [String] {
        var seen = Set<String>()
        return text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// The text as one line: line breaks become spaces, trimmed.
    static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// A date as shown in the knowledge views: the day, with the time when there is one.
    static func format(_ date: DateValue) -> String {
        date.date().formatted(date: .abbreviated, time: date.hasTime ? .shortened : .omitted)
    }

    /// The size of a page body, e.g. `3.2 KB`.
    static func size(of body: String) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(body.utf8.count), countStyle: .file)
    }
}

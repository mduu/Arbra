import Foundation

/// Merges an edit with a write that is still waiting (notes are written after a short pause while typing). Editors
/// build each change on the last written value, so a change made during the pause would otherwise drop what was typed.
public enum EditMerge {
    /// The task to write: `incoming`, keeping the waiting body when `incoming` changes another field and still carries
    /// the written (stale) body. An `incoming` equal to the written task is the text taken back (undo): it wins.
    public static func task(_ incoming: TaskItem, written: TaskItem?, waiting: TaskItem?) -> TaskItem {
        guard let written, let waiting, incoming.body == written.body, incoming != written else { return incoming }
        var merged = incoming
        merged.body = waiting.body
        return merged
    }

    /// The page to write: the waiting page with every field `incoming` changed against the written one.
    public static func page(_ incoming: KnowledgePage, written: KnowledgePage?, waiting: KnowledgePage?)
        -> KnowledgePage
    {
        guard let written, var merged = waiting else { return incoming }
        if incoming.title != written.title { merged.title = incoming.title }
        if incoming.summary != written.summary { merged.summary = incoming.summary }
        if incoming.tags != written.tags { merged.tags = incoming.tags }
        if incoming.related != written.related { merged.related = incoming.related }
        if incoming.body != written.body { merged.body = incoming.body }
        return merged
    }
}

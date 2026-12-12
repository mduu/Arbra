import Foundation
import MinaCore

/// Adding and deleting groups, deleting lists, and duplicate contexts.
extension ContainerStore {
    /// Deletes a list. With a target (the Inbox, usually) its tasks move there first; without, they go with it.
    public func deleteList(_ id: ItemID, movingTasksTo target: ListRef?) throws {
        guard let list = snapshot.list(id) else { throw StoreError.notFound(id) }
        if let target, target != .list(id) {
            for task in snapshot.tasks(in: .list(id)) { try move(task.id, to: target) }
        }
        for task in snapshot.tasks(in: .list(id)) { snapshot.taskFiles[task.id] = nil }
        try fileSystem.remove(layout.listFolder(list.folder))
        documents = documents.filter { !$0.key.path.hasPrefix(layout.listFolder(list.folder).path) }
        snapshot.tasks[.list(id)] = nil
        snapshot.lists.removeAll { $0.id == id }
    }

    /// Deletes a group; its lists stay, without a group.
    public func deleteGroup(_ id: ItemID) throws {
        guard let file = groupFiles[id] else { throw StoreError.notFound(id) }
        for var list in snapshot.lists where list.group == id {
            list.group = nil
            try update(list)
        }
        try fileSystem.remove(file)
        groupFiles[id] = nil
        documents[file] = nil
        snapshot.groups.removeAll { $0.id == id }
    }

    /// Adds a group of lists.
    @discardableResult
    public func addGroup(title: String) throws -> ListGroup {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw StoreError.invalidTitle }
        let lastOrder = snapshot.groups.compactMap(\.order).max()
        let group = ListGroup(title: title, order: FractionalIndex.between(lastOrder, nil))
        let file = layout.groups.appending(path: Slug.fileName(title: title, id: group.id))
        try write(GroupCodec.encode(group), to: file)
        groupFiles[group.id] = file
        snapshot.groups.append(group)
        return group
    }

    /// A context file copied in the Finder repeats its id; the first one wins and the copy is reported.
    func dropDuplicateContexts(from next: inout Snapshot) {
        var seen = Set<ItemID>()
        let unique = next.contexts.filter { seen.insert($0.id).inserted }
        guard unique.count != next.contexts.count else { return }
        next.contexts = unique
        next.problems[layout.contexts] = "Two context files have the same id; only the first is used."
    }
}

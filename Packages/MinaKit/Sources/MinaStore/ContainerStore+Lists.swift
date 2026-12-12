import Foundation
import MinaCore

/// Adding and deleting groups, deleting lists.
extension ContainerStore {
    /// Deletes a list. With a target (the Inbox, usually) its tasks move there first; without, they go with it.
    public func deleteList(_ id: ItemID, movingTasksTo target: ListRef?) throws {
        guard let list = snapshot.list(id) else { throw StoreError.notFound(id) }
        if let target, target != .list(id) {
            for task in snapshot.tasks(in: .list(id)) { try move(task.id, to: target) }
        }
        // Only the files the index knows: a file it could not read (or not yet) stays, and so does the folder then.
        for task in snapshot.tasks(in: .list(id)) {
            if let file = snapshot.taskFiles[task.id] {
                try fileSystem.remove(file)
                documents[file] = nil
            }
            snapshot.taskFiles[task.id] = nil
        }
        let folder = layout.listFolder(list.folder)
        try fileSystem.remove(layout.listSettings(list.folder))
        documents[layout.listSettings(list.folder)] = nil
        if (try? fileSystem.contents(of: folder))?.isEmpty ?? false { try fileSystem.remove(folder) }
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
}

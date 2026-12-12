import Foundation
import MinaCore

/// The in-memory index of the container: what the UI, the CLI and the MCP server read (`specs/architecture.md` §4).
public struct Snapshot: Sendable, Equatable {
    public var groups: [ListGroup]
    public var lists: [TaskList]
    /// Tasks per list, in their order.
    public var tasks: [ListRef: [TaskItem]]
    /// Where each task's file is.
    public var taskFiles: [ItemID: URL]
    /// Files that could not be read, with the reason (shown, never silently dropped).
    public var problems: [URL: String]
    /// The theme from `mina.md` (`terracotta`, `amber`, `gold`); nil if not set.
    public var theme: String?

    public init(
        groups: [ListGroup] = [], lists: [TaskList] = [], tasks: [ListRef: [TaskItem]] = [:],
        taskFiles: [ItemID: URL] = [:],
        problems: [URL: String] = [:]
    ) {
        self.groups = groups
        self.lists = lists
        self.tasks = tasks
        self.taskFiles = taskFiles
        self.problems = problems
    }

    public func tasks(in list: ListRef) -> [TaskItem] { tasks[list] ?? [] }

    public func list(_ id: ItemID) -> TaskList? { lists.first { $0.id == id } }

    /// The list a task is in.
    public func listRef(of taskID: ItemID) -> ListRef? {
        tasks.first { $0.value.contains { $0.id == taskID } }?.key
    }

    public func task(_ id: ItemID) -> TaskItem? {
        tasks.values.lazy.flatMap { $0 }.first { $0.id == id }
    }

    /// Lists of a group (nil: lists without a group), in order.
    public func lists(in group: ItemID?) -> [TaskList] {
        lists.filter { $0.group == group }
    }

    public var allTasks: [TaskItem] { tasks.values.flatMap { $0 } }
}

extension Array where Element == TaskItem {
    /// Sorted for a list: open tasks by order, then done tasks, newest first.
    func sortedForList() -> [TaskItem] {
        sorted { lhs, rhs in
            switch (lhs.done, rhs.done) {
            case (nil, nil):
                return (lhs.order ?? "~", lhs.created) < (rhs.order ?? "~", rhs.created)
            case (nil, _?): return true
            case (_?, nil): return false
            case (let left?, let right?): return left > right
            }
        }
    }
}

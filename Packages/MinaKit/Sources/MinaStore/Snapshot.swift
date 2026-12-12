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
    /// The personal contexts from `mina.md`: the top of the inheritance.
    public var personalContexts: [ItemID] = []
    public var contexts: [ContextItem] = []
    public var topics: [KnowledgeTopic] = []
    /// The newest state of each task on any host.
    public var statuses: [ItemID: HostStatus] = [:]
    public var hosts: [HostInfo] = []
    public var automations: [Automation] = []
    /// Knowledge proposed by agents on every host, oldest first.
    public var proposals: [KnowledgeProposal] = []
    /// Automation runs of every host, newest first.
    public var runs: [AutomationRun] = []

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

    public func context(_ id: ItemID) -> ContextItem? { contexts.first { $0.id == id } }

    public func topic(_ id: ItemID) -> KnowledgeTopic? { topics.first { $0.id == id } }

    public func group(_ id: ItemID) -> ListGroup? { groups.first { $0.id == id } }

    /// The contexts in effect for a list (settings → group → list).
    public func effectiveContexts(of list: ListRef) -> [ContextResolver.Effective] {
        guard case .list(let id) = list, let list = self.list(id) else {
            return ContextResolver.resolve(personal: personalContexts, group: nil, list: nil, task: nil)
        }
        let group = list.group.flatMap(self.group).map { ContextChoice(added: $0.contexts) }
        return ContextResolver.resolve(personal: personalContexts, group: group, list: list.contexts, task: nil)
    }

    /// The contexts in effect for a task (settings → group → list → task).
    public func effectiveContexts(of task: TaskItem) -> [ContextResolver.Effective] {
        let listRef = listRef(of: task.id) ?? .inbox
        var group: ContextChoice?
        var listChoice: ContextChoice?
        if case .list(let id) = listRef, let list = self.list(id) {
            group = list.group.flatMap(self.group).map { ContextChoice(added: $0.contexts) }
            listChoice = list.contexts
        }
        return ContextResolver.resolve(personal: personalContexts, group: group, list: listChoice, task: task.contexts)
    }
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

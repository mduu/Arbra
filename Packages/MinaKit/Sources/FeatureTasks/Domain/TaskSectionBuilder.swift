import Foundation
import MinaCore
import MinaStore

/// The sections of *Today*, *Scheduled* and a list, shared by the Mac and the iOS app.
public struct TaskSectionBuilder {
    public var snapshot: Snapshot
    public var rules: PlanningRules

    public init(snapshot: Snapshot, rules: PlanningRules = PlanningRules()) {
        self.snapshot = snapshot
        self.rules = rules
    }

    public func today() -> [TaskSection] {
        let today = snapshot.allTasks.filter(rules.isInToday)
        let overdue = today.filter(rules.isOverdue)
        let rest = today.filter { !rules.isOverdue($0) }
        return [
            TaskSection(id: "overdue", title: "Overdue", tasks: sortedByDate(overdue)),
            TaskSection(id: "due", title: "Due today", tasks: sortedByDate(rest.filter { $0.due != nil })),
            TaskSection(id: "started", title: "Started", tasks: rest.filter { $0.due == nil }),
        ].filter { !$0.tasks.isEmpty }
    }

    public func scheduled() -> [TaskSection] {
        let tasks = snapshot.allTasks.filter { rules.bucket($0) != nil }
        return PlanningRules.Bucket.allCases.map { bucket in
            TaskSection(
                id: "\(bucket)", title: bucket.title, tasks: sortedByDate(tasks.filter { rules.bucket($0) == bucket }))
        }.filter { !$0.tasks.isEmpty }
    }

    /// A list: open tasks, those that start later (when shown), and completed ones (collapsible).
    public func list(_ list: ListRef, showsLater: Bool) -> [TaskSection] {
        let tasks = snapshot.tasks(in: list)
        let open = tasks.filter { !$0.isDone }
        let later = open.filter(rules.startsLater)
        var sections = [TaskSection(id: "open", tasks: open.filter { !rules.startsLater($0) })]
        if showsLater, !later.isEmpty { sections.append(TaskSection(id: "later", title: "Starts later", tasks: later)) }
        let done = tasks.filter(\.isDone)
        if !done.isEmpty {
            sections.append(TaskSection(id: "done", title: "Completed", tasks: done, collapsible: true))
        }
        return sections
    }

    /// Open tasks that start later in a list (for the "Show later" control).
    public func laterCount(in list: ListRef) -> Int {
        snapshot.tasks(in: list).filter(rules.startsLater).count
    }

    func sortedByDate(_ tasks: [TaskItem]) -> [TaskItem] {
        tasks.sorted {
            (rules.planningDate($0) ?? .distantFuture, $0.title) < (rules.planningDate($1) ?? .distantFuture, $1.title)
        }
    }
}

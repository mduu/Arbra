import FeatureTasks
import Foundation
import MinaCore

/// The task sections of the sidebar entries (lists, Today, Scheduled, Needs you).
extension AppModel {
    /// The sections of the selected sidebar entry.
    func sections(rules: PlanningRules = PlanningRules()) -> [TaskSection] {
        switch selection {
        case .inbox: return listSections(.inbox, rules: rules)
        case .list(let id): return listSections(.list(id), rules: rules)
        case .today:
            let today = snapshot.allTasks.filter(rules.isInToday)
            let overdue = today.filter(rules.isOverdue)
            let rest = today.filter { !rules.isOverdue($0) }
            let dueToday = rest.filter { $0.due != nil }
            let started = rest.filter { $0.due == nil }
            return [
                TaskSection(id: "overdue", title: "Overdue", tasks: sortedByDate(overdue, rules)),
                TaskSection(id: "due", title: "Due today", tasks: sortedByDate(dueToday, rules)),
                TaskSection(id: "started", title: "Started", tasks: started),
            ].filter { !$0.tasks.isEmpty }
        case .scheduled:
            let tasks = snapshot.allTasks.filter { rules.bucket($0) != nil }
            return PlanningRules.Bucket.allCases.map { bucket in
                TaskSection(
                    id: "\(bucket)", title: bucket.title,
                    tasks: sortedByDate(tasks.filter { rules.bucket($0) == bucket }, rules))
            }.filter { !$0.tasks.isEmpty }
        case .needsYou:
            let ids = Set(sessions.needingYou.map(\.taskID))
            return [TaskSection(id: "needs", tasks: snapshot.allTasks.filter { ids.contains($0.id) })]
        case .knowledge, .contexts, .hosts, .automations, nil:
            return []
        }
    }

    func listSections(_ list: ListRef, rules: PlanningRules) -> [TaskSection] {
        let tasks = snapshot.tasks(in: list)
        let open = tasks.filter { !$0.isDone }
        let current = open.filter { !rules.startsLater($0) }
        let later = open.filter(rules.startsLater)
        var sections = [TaskSection(id: "open", tasks: current)]
        if showsLater, !later.isEmpty { sections.append(TaskSection(id: "later", title: "Starts later", tasks: later)) }
        let done = tasks.filter(\.isDone)
        if !done.isEmpty {
            sections.append(TaskSection(id: "done", title: "Completed", tasks: done, collapsible: true))
        }
        return sections
    }

    func sortedByDate(_ tasks: [TaskItem], _ rules: PlanningRules) -> [TaskItem] {
        tasks.sorted {
            (rules.planningDate($0) ?? .distantFuture, $0.title) < (rules.planningDate($1) ?? .distantFuture, $1.title)
        }
    }

    /// Open tasks that start later in a list (for the "Show later" control).
    func laterCount(in list: ListRef) -> Int {
        snapshot.tasks(in: list).filter(PlanningRules().startsLater).count
    }
}

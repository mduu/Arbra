import FeatureTasks
import Foundation
import MinaCore

/// The task sections of the sidebar entries (lists, Today, Scheduled, Needs you).
extension AppModel {
    /// The sections of the selected sidebar entry.
    func sections(rules: PlanningRules = PlanningRules()) -> [TaskSection] {
        let builder = TaskSectionBuilder(snapshot: snapshot, rules: rules)
        switch selection {
        case .inbox: return builder.list(.inbox, showsLater: showsLater)
        case .list(let id): return builder.list(.list(id), showsLater: showsLater)
        case .today: return builder.today()
        case .scheduled: return builder.scheduled()
        case .needsYou:
            let ids = Set(sessions.needingYou.map(\.taskID))
            return [TaskSection(id: "needs", tasks: snapshot.allTasks.filter { ids.contains($0.id) })]
        case .knowledge, .contexts, .hosts, .automations, nil:
            return []
        }
    }

    /// Open tasks that start later in a list (for the "Show later" control).
    func laterCount(in list: ListRef) -> Int {
        TaskSectionBuilder(snapshot: snapshot).laterCount(in: list)
    }
}

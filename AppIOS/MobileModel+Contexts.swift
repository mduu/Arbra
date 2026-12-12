import FeatureContext
import FeatureTasks
import MinaCore
import MinaStore

/// The contexts of a task on the iPhone: which are in effect, which Mac they name and whether it may run the task.
/// The iPhone only writes the task's own context choice; Macs decide and run (product rules 3 and 4).
extension MobileModel {
    var contextChoices: [(id: ItemID, name: String)] {
        snapshot.contexts.map { ($0.id, $0.name) }
    }

    func contextEntries(of task: TaskItem) -> [EffectiveContextEntry] {
        snapshot.effectiveContexts(of: task).compactMap { item in
            snapshot.context(item.id).map { EffectiveContextEntry(id: item.id, name: $0.name, origin: item.origin) }
        }
    }

    func hostLine(of task: TaskItem) -> (host: String?, conflict: [String]) {
        let result = ContextResolver.host(of: snapshot.effectiveContexts(of: task), contexts: snapshot.contextsByID)
        return (result.host.map { hostNames[$0] ?? $0 }, result.conflict.map { hostNames[$0] ?? $0 })
    }

    func runTarget(of task: TaskItem) -> RunTarget {
        RunTarget(
            effective: snapshot.effectiveContexts(of: task), contexts: snapshot.contextsByID, hostNames: hostNames)
    }

    func setContexts(_ choice: ContextChoice, of task: TaskItem) {
        var updated = task
        updated.contexts = choice
        update(updated)
    }

    private var hostNames: [String: String] {
        Dictionary(snapshot.hosts.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
    }
}

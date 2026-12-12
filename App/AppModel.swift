import FeatureLists
import Foundation
import MinaCore
import MinaStore
import OSLog
import Observation
import Platform

/// The app's state: the data root, the store and the current snapshot. Files are the source of truth;
/// changes on disk (iCloud, an editor, an agent) are picked up by the watcher and reloaded.
@MainActor @Observable
final class AppModel {
    private(set) var snapshot = Snapshot()
    private(set) var dataRoot: DataRoot?
    private(set) var errorMessage: String?
    var selection: SidebarItem? = .inbox

    @ObservationIgnored private var store: ContainerStore?
    @ObservationIgnored private var watcher: DirectoryWatcher?
    @ObservationIgnored private let logger = Logger(subsystem: "com.marcduerst.mina", category: "app")

    /// Resolves the data root, prepares and loads the container, writes this host's file and starts watching.
    func start() async {
        let root = await Task.detached { DataRoot.resolve() }.value
        dataRoot = root
        let store = ContainerStore(layout: ContainerLayout(root: root.url))
        self.store = store
        do {
            try await store.prepare()
            snapshot = try await store.load()
            let host = HostIdentity.current { ItemID.random().rawValue }
            try await store.writeHost(id: host.id, name: host.name)
        } catch {
            report(error)
        }
        applySelectArgument()
        watcher = DirectoryWatcher(url: root.url) { [weak self] _ in
            Task { @MainActor in await self?.reload() }
        }
    }

    /// `--select=inbox|today|scheduled|needs-you|<list id>` picks the sidebar entry at launch (screenshots).
    private func applySelectArgument(_ arguments: [String] = CommandLine.arguments) {
        guard let value = arguments.first(where: { $0.hasPrefix("--select=") })?.dropFirst("--select=".count) else {
            return
        }
        switch value {
        case "inbox": selection = .inbox
        case "today": selection = .today
        case "scheduled": selection = .scheduled
        case "needs-you": selection = .needsYou
        default: if let id = ItemID(String(value)) { selection = .list(id) }
        }
    }

    func reload() async {
        guard let store else { return }
        do {
            snapshot = try await store.load()
        } catch {
            report(error)
        }
    }

    // MARK: Actions

    func addTask(_ title: String, to list: ListRef) {
        perform { try await $0.addTask(title: title, to: list) }
    }

    func toggle(_ task: TaskItem) {
        perform { try await $0.setDone(task.id, !task.isDone) }
    }

    func delete(_ task: TaskItem) {
        perform { try await $0.delete(task.id) }
    }

    func addList(_ title: String, group: ItemID? = nil) {
        perform { store in
            let list = try await store.addList(title: title, group: group)
            await MainActor.run { self.selection = .list(list.id) }
        }
    }

    func addGroup(_ title: String) {
        perform { try await $0.addGroup(title: title) }
    }

    func dismissError() {
        errorMessage = nil
    }

    private func perform(_ action: @escaping @Sendable (ContainerStore) async throws -> Void) {
        guard let store else { return }
        Task {
            do {
                try await action(store)
                snapshot = await store.current
            } catch {
                report(error)
            }
        }
    }

    private func report(_ error: Error) {
        logger.error("Store error: \(String(describing: error), privacy: .public)")
        errorMessage = String(describing: error)
    }
}

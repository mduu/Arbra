import DesignSystem
import Foundation
import MinaCore
import MinaStore
import OSLog
import Observation
import Platform

/// The iOS app's state: the container's index, read and written through `MinaStore` (the one core). The iOS app
/// captures and edits tasks, lists and knowledge and shows the state of runs; it never runs an agent
/// (product rule 3) and writes only what the user writes (rule 2).
@Observable @MainActor
final class MobileModel {
    private(set) var snapshot = Snapshot()
    private(set) var dataRoot: DataRoot?
    var errorMessage: String?
    var calendarAccess: CalendarAccess = .notDetermined
    var calendars: [CalendarInfo] = []
    var events: [CalendarEvent] = []
    /// The device's calendars, or a demo day with `--demo-calendar` (screenshots).
    @ObservationIgnored let calendarSource: any CalendarSource =
        CommandLine.arguments.contains("--demo-calendar") ? FakeCalendarSource.demo() : EventKitCalendarSource()
    @ObservationIgnored private var store: ContainerStore?
    /// Edits waiting to be written (typing pauses), so a change made meanwhile builds on them (`EditMerge`).
    @ObservationIgnored private var waitingTasks: [ItemID: TaskItem] = [:]
    @ObservationIgnored private var waitingPages: [String: KnowledgePage] = [:]
    /// Body-only edits wait 0.6 s for the next keystroke (as on the Mac), so typing a note is one write, not one per
    /// key; `flushPendingWrites()` writes them at once when the app goes to the background.
    @ObservationIgnored private var pendingWrites:
        [String: (task: Task<Void, Never>, write: @Sendable (ContainerStore) async throws -> Void)] = [:]
    @ObservationIgnored private let logger = Logger(subsystem: "com.marcduerst.mina", category: "mobile")

    var theme: MinaTheme { snapshot.theme.flatMap(MinaTheme.init(rawValue:)) ?? .default }

    func start() async {
        let root = await Task.detached { DataRoot.resolve() }.value
        dataRoot = root
        let store = ContainerStore(layout: ContainerLayout(root: root.url))
        self.store = store
        do {
            try await store.prepare()
            snapshot = try await store.load()
        } catch {
            report(error)
        }
        await refreshCalendar()
    }

    /// Reads the container again: on launch, when the app comes to the front and on pull to refresh (iCloud cannot
    /// wake the app when a file changes, `specs/architecture.md`).
    func reload() async {
        guard let store else { return }
        do {
            snapshot = try await store.load()
        } catch {
            report(error)
        }
        await refreshCalendar()
    }

    // MARK: Tasks

    /// Adds a task typed in the capture field: plain-word dates, `!` and `#tags` are understood.
    func quickAdd(_ text: String, to list: ListRef = .inbox) {
        let entry = QuickEntry.parse(text)
        guard !entry.title.isEmpty else { return }
        perform { store in
            try await store.addTask(title: entry.title, to: list) { task in
                task.due = entry.due
                task.flagged = entry.flagged
                task.tags = entry.tags
            }
        }
    }

    func toggle(_ task: TaskItem) { perform { try await $0.setDone(task.id, !task.isDone) } }

    func update(_ task: TaskItem) {
        let key = "task-\(task.id.rawValue)"
        let written = snapshot.task(task.id)
        let merged = EditMerge.task(task, written: written, waiting: waitingTasks[task.id])
        var previous = written
        previous?.body = merged.body
        let write: @Sendable (ContainerStore) async throws -> Void = { try await $0.update(merged) }
        if previous == merged {
            waitingTasks[task.id] = merged
            debounce(key, write)
        } else {
            cancelPending(key)
            perform(write)
        }
    }

    func delete(_ task: TaskItem) {
        cancelPending("task-\(task.id.rawValue)")
        perform { try await $0.delete(task.id) }
    }

    func move(_ task: TaskItem, to list: ListRef) { perform { try await $0.move(task.id, to: list) } }

    // MARK: Lists and groups

    func addList(_ title: String, group: ItemID? = nil) {
        perform { _ = try await $0.addList(title: title, group: group) }
    }
    func addGroup(_ title: String) { perform { _ = try await $0.addGroup(title: title) } }

    /// Deletes a list; its tasks go to the Inbox unless `withTasks`.
    func delete(_ list: TaskList, withTasks: Bool) {
        perform { try await $0.deleteList(list.id, movingTasksTo: withTasks ? nil : .inbox) }
    }

    /// Deletes a group; its lists stay, without group.
    func delete(_ group: ListGroup) { perform { try await $0.deleteGroup(group.id) } }

    func move(_ list: TaskList, toGroup group: ItemID?) {
        var moved = list
        moved.group = group
        let final = moved
        perform { try await $0.update(final) }
    }

    func rename(_ list: TaskList, to title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title != list.title else { return }
        var renamed = list
        renamed.title = title
        let final = renamed
        perform { try await $0.update(final) }
    }

    /// The name of a list, "Inbox" for the built-in one.
    func title(of ref: ListRef) -> String {
        if case .list(let id) = ref { return snapshot.list(id)?.title ?? "List" }
        return "Inbox"
    }

    /// Whether the data stays on this iPhone: no iCloud container (not signed in, iCloud Drive off) and no folder
    /// chosen for development.
    var isLocalOnly: Bool {
        dataRoot?.kind == .folder && !CommandLine.arguments.contains { $0.hasPrefix("--data-root=") }
    }

    var listChoices: [(ref: ListRef, title: String)] {
        [(.inbox, "Inbox")] + snapshot.lists.map { (.list($0.id), $0.title) }
    }

    /// The state of each task's latest run on any Mac, for the rows ("Running", "Needs you").
    var statuses: [ItemID: String] {
        snapshot.statuses.mapValues(\.state.label)
    }

    // MARK: Knowledge

    func addPage(_ title: String, to topicID: ItemID) {
        perform { _ = try await $0.addPage(title: title, to: topicID) }
    }
    func update(_ page: KnowledgePage, in topicID: ItemID) {
        let key = "page-\(topicID.rawValue)-\(page.fileName)"
        let written = snapshot.topic(topicID)?.pages.first { $0.fileName == page.fileName }
        let merged = EditMerge.page(page, written: written, waiting: waitingPages[key])
        waitingPages[key] = merged
        debounce(key) { try await $0.update(merged, in: topicID) }
    }

    func deletePage(_ fileName: String, in topicID: ItemID) {
        cancelPending("page-\(topicID.rawValue)-\(fileName)")
        perform { try await $0.deletePage(fileName, in: topicID) }
    }

    // MARK: Helpers

    func flushPendingWrites() {
        let writes = pendingWrites.values.map(\.write)
        pendingWrites.values.forEach { $0.task.cancel() }
        pendingWrites = [:]
        waitingTasks = [:]
        waitingPages = [:]
        writes.forEach(perform)
    }

    private func debounce(_ key: String, _ write: @escaping @Sendable (ContainerStore) async throws -> Void) {
        pendingWrites[key]?.task.cancel()
        let task = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled, let self else { return }
            pendingWrites[key] = nil
            forgetWaiting(key)
            perform(write)
        }
        pendingWrites[key] = (task, write)
    }

    private func cancelPending(_ key: String) {
        pendingWrites.removeValue(forKey: key)?.task.cancel()
        forgetWaiting(key)
    }

    private func forgetWaiting(_ key: String) {
        waitingPages[key] = nil
        if key.hasPrefix("task-"), let id = ItemID(String(key.dropFirst(5))) { waitingTasks[id] = nil }
    }

    func perform(_ action: @escaping @Sendable (ContainerStore) async throws -> Void) {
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
        logger.error("Store error: \(error, privacy: .private)")
        errorMessage = error.localizedDescription
    }
}

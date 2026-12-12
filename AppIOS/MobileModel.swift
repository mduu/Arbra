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
    func update(_ task: TaskItem) { perform { try await $0.update(task) } }
    func delete(_ task: TaskItem) { perform { try await $0.delete(task.id) } }
    func move(_ task: TaskItem, to list: ListRef) { perform { try await $0.move(task.id, to: list) } }
    func addList(_ title: String) { perform { _ = try await $0.addList(title: title, group: nil) } }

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
    func update(_ page: KnowledgePage, in topicID: ItemID) { perform { try await $0.update(page, in: topicID) } }
    func addTopic(_ title: String) { perform { _ = try await $0.addTopic(title: title) } }

    // MARK: Helpers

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
        logger.error("Store error: \(error, privacy: .public)")
        errorMessage = "\(error)"
    }
}

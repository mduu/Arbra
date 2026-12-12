import AgentAccess
import DesignSystem
import FeatureActivity
import FeatureKnowledge
import FeatureLists
import FeatureSessions
import FeatureTasks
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
    var errorMessage: String?
    var selection: SidebarItem? = .inbox {
        didSet { if oldValue != selection { selectedTaskID = nil } }
    }
    var selectedTaskID: ItemID?
    var selectedContextID: ItemID?
    var knowledgeSelection: KnowledgeSelection?
    private(set) var host: HostIdentity?
    var showsLater = false
    var showsCommandPalette = false

    /// The theme from `mina.md`, Terracotta if unset.
    var theme: MinaTheme { snapshot.theme.flatMap(MinaTheme.init(rawValue:)) ?? .default }

    var calendarAccess: CalendarAccess = .notDetermined
    var calendars: [CalendarInfo] = []
    var events: [CalendarEvent] = []

    @ObservationIgnored let calendarSource: any CalendarSource
    @ObservationIgnored let scheduler: any NotificationScheduling
    @ObservationIgnored let meetingNoteWindow = MeetingNoteWindow()
    @ObservationIgnored var calendarTask: Task<Void, Never>?
    @ObservationIgnored private var pendingUpdates: [ItemID: Task<Void, Never>] = [:]
    @ObservationIgnored var store: ContainerStore?
    @ObservationIgnored let sessions = SessionHub()
    @ObservationIgnored let terminals = TerminalViewStore()
    @ObservationIgnored let usage = ClaudeUsageModel()
    @ObservationIgnored var mcpHost: MCPServerHost?
    @ObservationIgnored var mcpURL: URL?
    @ObservationIgnored private var watcher: DirectoryWatcher?
    @ObservationIgnored private let logger = Logger(subsystem: "com.marcduerst.mina", category: "app")

    init(arguments: [String] = CommandLine.arguments) {
        if arguments.contains("--demo-calendar") {
            calendarSource = FakeCalendarSource.demo()
            scheduler = FakeNotificationScheduler(authorized: true)
        } else {
            calendarSource = EventKitCalendarSource()
            scheduler = UserNotificationScheduler()
        }
    }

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
            self.host = host
            try await store.writeHost(id: host.id, name: host.name)
        } catch {
            report(error)
        }
        sessions.onChange = { [weak self] record, previous in self?.sessionChanged(record, previous: previous) }
        await startAgentAccess(store: store)
        sessions.readLogs()
        usage.probe = { try await ClaudeUsageProbe().probe() }
        applySelectArgument()
        await startPlanning()
        applyStartSessionArgument()
        watcher = DirectoryWatcher(url: root.url) { [weak self] _ in
            Task { @MainActor in await self?.reload() }
        }
    }

    /// `--select=inbox|today|scheduled|needs-you|<list id>` picks the sidebar entry at launch (screenshots).
    private func applySelectArgument(_ arguments: [String] = CommandLine.arguments) {
        guard let value = arguments.first(where: { $0.hasPrefix("--select=") })?.dropFirst("--select=".count) else {
            return
        }
        let named: [Substring: SidebarItem] = [
            "inbox": .inbox, "today": .today, "scheduled": .scheduled, "needs-you": .needsYou, "knowledge": .knowledge,
            "contexts": .contexts,
        ]
        if let item = named[value] {
            selection = item
        } else if let id = ItemID(String(value)) {
            selection = .list(id)
        }
        if let context = arguments.first(where: { $0.hasPrefix("--select-context=") })
            .flatMap({ ItemID(String($0.dropFirst("--select-context=".count))) })
        {
            selectedContextID = context
        }
        if let task = arguments.first(where: { $0.hasPrefix("--select-task=") }).flatMap({
            ItemID(String($0.dropFirst("--select-task=".count)))
        }) {
            selectedTaskID = task
        }
    }

    func reload() async {
        guard let store else { return }
        do {
            snapshot = try await store.load()
            rescheduleNotifications()
        } catch {
            report(error)
        }
    }

    // MARK: Actions

    func addTask(_ title: String, to list: ListRef) {
        perform { try await $0.addTask(title: title, to: list) }
    }

    /// Adds a task typed in quick capture: plain-word dates, `!` and `#tags` are understood.
    func quickAdd(_ text: String, to list: ListRef = .inbox) {
        let entry = QuickEntry.parse(text)
        perform { store in
            try await store.addTask(title: entry.title, to: list) { task in
                task.due = entry.due
                task.flagged = entry.flagged
                task.tags = entry.tags
            }
        }
    }

    /// Writes a task. Text edits (notes typed key by key) are written after a short pause, not on every key.
    func update(_ task: TaskItem) {
        let onlyBodyChanged: Bool = {
            guard var previous = snapshot.task(task.id) else { return false }
            previous.body = task.body
            return previous == task
        }()
        pendingUpdates[task.id]?.cancel()
        guard onlyBodyChanged else {
            perform { try await $0.update(task) }
            return
        }
        pendingUpdates[task.id] = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            self?.perform { try await $0.update(task) }
        }
    }

    func move(_ task: TaskItem, to list: ListRef) {
        perform { try await $0.move(task.id, to: list) }
    }

    func setTheme(_ theme: MinaTheme) {
        perform { try await $0.setTheme(theme.rawValue) }
    }

    /// Shows a task: selects its list and the task.
    func reveal(_ taskID: ItemID) {
        guard let list = snapshot.listRef(of: taskID) else { return }
        switch list {
        case .inbox: selection = .inbox
        case .list(let id): selection = .list(id)
        }
        selectedTaskID = taskID
    }

    var selectedTask: TaskItem? { selectedTaskID.flatMap(snapshot.task) }

    /// Lists for pickers: the inbox first, then every list.
    var listChoices: [(ref: ListRef, title: String)] {
        [(.inbox, "Inbox")] + snapshot.lists.map { (.list($0.id), $0.title) }
    }

    /// The list name of every task (smart views show where a task lives).
    var listNames: [ItemID: String] {
        var names: [ItemID: String] = [:]
        for (ref, tasks) in snapshot.tasks {
            let name: String
            switch ref {
            case .inbox: name = "Inbox"
            case .list(let id): name = snapshot.list(id)?.title ?? ""
            }
            for task in tasks { names[task.id] = name }
        }
        return names
    }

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
        case .knowledge, .contexts, nil:
            return []
        }
    }

    private func listSections(_ list: ListRef, rules: PlanningRules) -> [TaskSection] {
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

    private func sortedByDate(_ tasks: [TaskItem], _ rules: PlanningRules) -> [TaskItem] {
        tasks.sorted {
            (rules.planningDate($0) ?? .distantFuture, $0.title) < (rules.planningDate($1) ?? .distantFuture, $1.title)
        }
    }

    /// Open tasks that start later in a list (for the "Show later" control).
    func laterCount(in list: ListRef) -> Int {
        snapshot.tasks(in: list).filter(PlanningRules().startsLater).count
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

    func perform(_ action: @escaping @Sendable (ContainerStore) async throws -> Void) {
        guard let store else { return }
        Task {
            do {
                try await action(store)
                snapshot = await store.current
                rescheduleNotifications()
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

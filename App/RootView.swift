import DesignSystem
import FeatureActivity
import FeatureAutomations
import FeatureContext
import FeatureHosts
import FeatureKnowledge
import FeatureLists
import FeaturePlanning
import FeatureTasks
import MinaCore
import SwiftUI

/// The main window: sidebar, list and detail (specs/ux_design.md §2).
struct RootView: View {
    @Bindable var model: AppModel
    @Environment(\.minaPalette) var palette
    @State private var newListTitle = ""
    @State private var showsNewList = false
    @State private var newGroupTitle = ""
    @State private var showsNewGroup = false
    @State private var showsProblems = false
    @State private var settingsTarget: SettingsTarget?
    @State private var listToDelete: TaskList?
    @State private var groupToDelete: ListGroup?
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        NavigationSplitView {
            sidebar
        } content: {
            content
        } detail: {
            detail
                .navigationSplitViewColumnWidth(min: 380, ideal: 480)
        }
        .tint(palette.primary)
        .sheet(isPresented: $model.showsCommandPalette) { CommandPalette(model: model) }
        .sheet(item: $settingsTarget) { target in ListSettingsSheet(model: model, target: target) }
        .modifier(DeleteListDialogs(model: model, list: $listToDelete, group: $groupToDelete))
        .onChange(of: model.terminalWindowRequest) { _, id in
            guard let id else { return }
            openWindow(id: "terminal", value: id)
            model.terminalWindowRequest = nil
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(get: { model.errorMessage != nil }, set: { _ in model.dismissError() })
        ) {
            Button("OK") { model.dismissError() }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private func taskDetail(
        _ task: TaskItem, effective: [ContextResolver.Effective], hostLine: (host: String?, conflict: [String])
    ) -> some View {
        TaskDetailView(
            task: task, lists: model.listChoices, currentList: model.snapshot.listRef(of: task.id),
            onChange: { model.update($0) }, onMove: { model.move(task, to: $0) },
            onDelete: {
                model.delete(task)
                model.selectedTaskID = nil
            },
            contextSection: {
                EffectiveContextsView(
                    entries: model.entries(effective), available: model.contextChoices, host: hostLine.host,
                    hostConflict: hostLine.conflict,
                    onAdd: { model.setContexts(AppModel.adding($0, to: task.contexts), of: task) },
                    onRemove: { model.setContexts(AppModel.removing($0, from: task.contexts), of: task) })
            }
        )
        .remoteControl(inherited: model.inheritedRemoteControl(of: task))
        .scrollContentBackground(.hidden)
        .background(palette.elevated)
        .id(task.id)
    }

    // MARK: Sidebar

    private var sidebar: some View {
        List(selection: $model.selection) {
            Section {
                SidebarLabel("Needs you", systemImage: "exclamationmark.bubble").badge(model.sessions.needingYou.count)
                    .tag(SidebarItem.needsYou)
                SidebarLabel("Today", systemImage: "sun.max").badge(todayCount).tag(SidebarItem.today)
                SidebarLabel("Scheduled", systemImage: "calendar").tag(SidebarItem.scheduled)
                SidebarLabel("Inbox", systemImage: "tray").badge(openCount(.inbox)).tag(SidebarItem.inbox)
            }
            ListSidebarSection(
                groups: model.snapshot.groups, lists: model.snapshot.lists, counts: listCounts,
                actions: ListSidebarActions(
                    listSettings: { settingsTarget = .list($0.id) }, groupSettings: { settingsTarget = .group($0.id) },
                    move: { model.move($0, to: $1) }, placeLists: { model.placeLists($0, inGroup: $1, at: $2) },
                    placeGroup: { model.placeGroup($0, at: $1) }, deleteList: { listToDelete = $0 },
                    deleteGroup: { groupToDelete = $0 }))
            Section("More") {
                SidebarLabel("Knowledge", systemImage: "books.vertical").badge(model.snapshot.proposals.count)
                    .tag(SidebarItem.knowledge)
                SidebarLabel("Contexts", systemImage: "square.stack.3d.up").tag(SidebarItem.contexts)
                SidebarLabel("Automations", systemImage: "clock.arrow.2.circlepath").tag(SidebarItem.automations)
                SidebarLabel("Hosts", systemImage: "desktopcomputer").tag(SidebarItem.hosts)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.sidebar)
        .foregroundStyle(palette.sbText)
        .tint(palette.sbDot1)
        .listItemTint(.fixed(palette.sbDot1))
        .navigationSplitViewColumnWidth(min: 200, ideal: 240)
        // The footer has the sidebar's own background: the list scrolls above it, never under it.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                Rectangle().fill(palette.sbLine).frame(height: 1)
                sidebarFooter
            }
            .background(palette.sidebar)
        }
        .alert("New List", isPresented: $showsNewList) {
            TextField("Name", text: $newListTitle)
            Button("Create") {
                model.addList(newListTitle)
                newListTitle = ""
            }
            Button("Cancel", role: .cancel) { newListTitle = "" }
        }
        .alert("New Group", isPresented: $showsNewGroup) {
            TextField("Name", text: $newGroupTitle)
            Button("Create") {
                model.addGroup(newGroupTitle)
                newGroupTitle = ""
            }
            Button("Cancel", role: .cancel) { newGroupTitle = "" }
        }
    }

    private var sidebarFooter: some View {
        VStack(alignment: .leading, spacing: 6) {
            Menu {
                Button("New List…") { showsNewList = true }
                Button("New Group…") { showsNewGroup = true }
            } label: {
                Label("Add List", systemImage: "plus.circle")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Add a list or a group of lists")
            ClaudeUsageButton(model: model.usage)
            UpdateSidebarFooterItem()
            if !model.snapshot.problems.isEmpty {
                Button {
                    showsProblems = true
                } label: {
                    Label(
                        model.snapshot.problems.count == 1
                            ? "1 file can't be read" : "\(model.snapshot.problems.count) files can't be read",
                        systemImage: "exclamationmark.triangle")
                }
                .buttonStyle(.plain)
                .foregroundStyle(palette.warning)
                .font(.caption)
                .help("Show the files Mina could not read")
                .popover(isPresented: $showsProblems) { problemList }
            }
            if let root = model.dataRoot {
                Label(
                    root.kind == .iCloud ? "iCloud" : root.url.path,
                    systemImage: root.kind == .iCloud ? "icloud" : "folder"
                )
                .font(.caption)
                .foregroundStyle(palette.sbText2)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(root.url.path)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        switch model.selection {
        case .inbox:
            taskSections(title: "Inbox", empty: "Tasks you capture land here.", addTo: .inbox)
        case .list(let id):
            if let list = model.snapshot.list(id) {
                taskSections(title: list.title, empty: "Add the first task of \(list.title).", addTo: .list(id))
            } else {
                ContentUnavailableView("List not found", systemImage: "questionmark.folder")
            }
        case .today:
            todayContent
        case .scheduled:
            taskSections(
                title: "Scheduled", empty: "Tasks with a start or due date, by week.", symbol: "calendar",
                showsLists: true)
        case .knowledge:
            KnowledgeOutlineView(
                topics: model.snapshot.topics, selection: $model.knowledgeSelection, onAddTopic: { model.addTopic($0) },
                onAddPage: { model.addPage($1, to: $0) }, proposalCount: model.snapshot.proposals.count
            )
            .scrollContentBackground(.hidden)
            .background(palette.surface)
            .navigationTitle("Knowledge")
            .navigationSplitViewColumnWidth(min: 300, ideal: 400, max: 560)
        case .contexts:
            ContextListView(
                contexts: model.snapshot.contexts, selection: $model.selectedContextID, hostNames: model.hostNames,
                onAdd: { model.addContext($0) }
            )
            .scrollContentBackground(.hidden)
            .background(palette.surface)
            .navigationTitle("Contexts")
            .navigationSplitViewColumnWidth(min: 300, ideal: 400, max: 560)
        case .automations:
            AutomationListView(automations: model.automationRows, selection: $model.selectedAutomationID) {
                model.addAutomation(for: model.selectedTask)
            }
            .scrollContentBackground(.hidden)
            .background(palette.surface)
            .navigationTitle("Automations")
            .navigationSplitViewColumnWidth(min: 300, ideal: 400, max: 560)
        case .hosts:
            HostListView(hosts: model.hostRows)
                .scrollContentBackground(.hidden)
                .background(palette.surface)
                .navigationTitle("Hosts")
                .navigationSplitViewColumnWidth(min: 300, ideal: 400, max: 560)
        case .needsYou:
            taskSections(
                title: "Needs you", empty: "Sessions that wait for your answer or approval show up here.",
                symbol: "exclamationmark.bubble", showsLists: true)
        case nil:
            ContentUnavailableView(
                "Nothing selected", systemImage: "sidebar.left",
                description: Text("Pick an entry in the sidebar.")
            )
            .navigationSplitViewColumnWidth(min: 300, ideal: 400, max: 560)
        }
    }

    // MARK: Detail

    @ViewBuilder private var detail: some View {
        if model.selection == .knowledge {
            knowledgeDetail
        } else if model.selection == .contexts {
            contextDetail
        } else if model.selection == .automations {
            automationDetail
        } else if model.selection == .hosts {
            ContentUnavailableView(
                "How hosts pick up work", systemImage: "desktopcomputer",
                description: Text(
                    "A Mac starts a task by itself only when the task is marked “Run on its host” "
                        + "and its context names that Mac and allows running. Everything else you start yourself."
                )
            )
            .background(palette.elevated)
        } else if let task = model.selectedTask {
            let effective = model.snapshot.effectiveContexts(of: task)
            let hostLine = model.hostLine(effective)
            // The terminal area only when the task has a session to show; otherwise the details get the height
            // and the session bar sits below them.
            if model.hasSessionToShow(for: task.id) {
                VSplitView {
                    taskDetail(task, effective: effective, hostLine: hostLine)
                    SessionPane(model: model, task: task)
                        .frame(minHeight: 220, idealHeight: 380, maxHeight: .infinity)
                }
            } else {
                VStack(spacing: 0) {
                    taskDetail(task, effective: effective, hostLine: hostLine)
                    SessionPane(model: model, task: task)
                }
            }
        } else {
            ContentUnavailableView(
                "No task selected", systemImage: "square.dashed", description: Text("Select a task to see its details.")
            )
            .background(palette.elevated)
        }
    }

    // MARK: Counts
}

/// Counts and colours for the sidebar and Today.
extension RootView {
    func taskSections(
        title: String, empty: String, symbol: String = "checklist", addTo list: ListRef? = nil, showsLists: Bool = false
    ) -> some View {
        TaskSectionsView(
            sections: model.sections(), selection: $model.selectedTaskID, listNames: showsLists ? model.listNames : [:],
            statuses: sessionStatuses,
            emptyTitle: "No tasks", emptyText: empty, emptySymbol: symbol,
            onAdd: list.map { list in { model.quickAdd($0, to: list) } },
            onToggle: { model.toggle($0) }, onDelete: { model.delete($0) }
        )
        .scrollContentBackground(.hidden)
        .background(palette.surface)
        .navigationSplitViewColumnWidth(min: 300, ideal: 400, max: 560)
        .navigationTitle(title)
        .toolbar {
            if let list, model.laterCount(in: list) > 0 {
                Toggle(isOn: $model.showsLater) {
                    Label("Show later (\(model.laterCount(in: list)))", systemImage: "clock")
                }
                .help("Show tasks whose start date is still ahead")
            }
            Button {
                model.showsCommandPalette = true
            } label: {
                Label("Find", systemImage: "magnifyingglass")
            }
            .keyboardShortcut("k", modifiers: .command)
            .help("Find tasks and lists (⌘K)")
        }
        .id(model.selection)
    }

    /// The state label of each task's newest session (chips in the task lists).
    var sessionStatuses: [ItemID: String] {
        var labels: [ItemID: String] = [:]
        for record in model.sessions.sessions.sorted(by: { $0.started < $1.started })
        where record.state.isActive || record.state == .limited {
            labels[record.taskID] = record.state.label
        }
        return labels
    }

    func openCount(_ list: ListRef) -> Int {
        model.snapshot.tasks(in: list).filter { !$0.isDone }.count
    }

    var todayCount: Int {
        let rules = PlanningRules()
        return model.snapshot.allTasks.filter(rules.isInToday).count
    }

    var plannedToday: Effort {
        let rules = PlanningRules()
        return rules.plannedEffort(model.snapshot.allTasks.filter(rules.isInToday))
    }

    var calendarColors: [String: Color] {
        Dictionary(
            model.calendars.map { ($0.id, Color(hex: $0.colorHex) ?? .gray) }, uniquingKeysWith: { first, _ in first })
    }

    var listCounts: [ItemID: Int] {
        Dictionary(
            model.snapshot.lists.map { ($0.id, openCount(.list($0.id))) }, uniquingKeysWith: { first, _ in first })
    }
}

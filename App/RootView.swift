import DesignSystem
import FeatureLists
import FeaturePlanning
import FeatureTasks
import MinaCore
import SwiftUI

/// The main window: sidebar, list and detail (specs/ux_design.md §2).
struct RootView: View {
    @Bindable var model: AppModel
    @Environment(\.minaPalette) private var palette
    @State private var newListTitle = ""
    @State private var showsNewList = false
    @State private var newGroupTitle = ""
    @State private var showsNewGroup = false
    @State private var showsProblems = false

    var body: some View {
        NavigationSplitView {
            sidebar
        } content: {
            content
        } detail: {
            detail
        }
        .tint(palette.primary)
        .sheet(isPresented: $model.showsCommandPalette) { CommandPalette(model: model) }
        .alert(
            "Something went wrong",
            isPresented: Binding(get: { model.errorMessage != nil }, set: { _ in model.dismissError() })
        ) {
            Button("OK") { model.dismissError() }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    // MARK: Sidebar

    private var sidebar: some View {
        List(selection: $model.selection) {
            Section {
                Label("Needs you", systemImage: "exclamationmark.bubble").tag(SidebarItem.needsYou)
                Label("Today", systemImage: "sun.max").badge(todayCount).tag(SidebarItem.today)
                Label("Scheduled", systemImage: "calendar").tag(SidebarItem.scheduled)
                Label("Inbox", systemImage: "tray").badge(openCount(.inbox)).tag(SidebarItem.inbox)
            }
            ListSidebarSection(groups: model.snapshot.groups, lists: model.snapshot.lists, counts: listCounts)
        }
        .scrollContentBackground(.hidden)
        .background(palette.sidebar)
        .foregroundStyle(palette.sbText)
        .navigationSplitViewColumnWidth(min: 200, ideal: 240)
        .safeAreaInset(edge: .bottom) { sidebarFooter }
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

    private var problemList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Files Mina can't read").font(.headline)
            Text("They stay untouched. Fix them in an editor; Mina picks up the change.")
                .font(.callout).foregroundStyle(.secondary)
            ForEach(model.snapshot.problems.keys.sorted { $0.path < $1.path }, id: \.self) { url in
                VStack(alignment: .leading, spacing: 2) {
                    Text(url.lastPathComponent).font(.callout.monospaced())
                    Text(model.snapshot.problems[url] ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(3)
                }
            }
        }
        .padding(16)
        .frame(width: 380, alignment: .leading)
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
            HStack(alignment: .top, spacing: 0) {
                if model.calendarAccess == .granted {
                    ScrollView {
                        MeetingTimelineView(
                            events: model.todayEvents, calendarColors: calendarColors, notes: model.notedEventIDs,
                            onOpenNote: { model.openMeetingNote(for: $0) }
                        )
                        .padding(16)
                    }
                    .frame(width: 290)
                    .background(palette.elevated)
                    Divider()
                }
                taskSections(
                    title: "Today", empty: "Tasks that start today, are due today or are overdue show up here.",
                    symbol: "sun.max", showsLists: true)
            }
            .navigationSplitViewColumnWidth(min: 600, ideal: 720)
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    CapacityHeader(planned: plannedToday, freeMinutes: model.freeMinutesToday)
                }
            }
        case .scheduled:
            taskSections(
                title: "Scheduled", empty: "Tasks with a start or due date, by week.", symbol: "calendar",
                showsLists: true)
        case .needsYou, nil:
            ContentUnavailableView(
                "Nothing needs you", systemImage: "exclamationmark.bubble",
                description: Text("Sessions that wait for your answer show up here.")
            )
            .navigationTitle("Needs you")
            .navigationSplitViewColumnWidth(min: 300, ideal: 400)
        }
    }

    private func taskSections(
        title: String, empty: String, symbol: String = "checklist", addTo list: ListRef? = nil, showsLists: Bool = false
    ) -> some View {
        TaskSectionsView(
            sections: model.sections(), selection: $model.selectedTaskID, listNames: showsLists ? model.listNames : [:],
            emptyTitle: "No tasks", emptyText: empty, emptySymbol: symbol,
            onAdd: list.map { list in { model.quickAdd($0, to: list) } },
            onToggle: { model.toggle($0) }, onDelete: { model.delete($0) }
        )
        .scrollContentBackground(.hidden)
        .background(palette.surface)
        .navigationSplitViewColumnWidth(min: 300, ideal: 400)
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

    // MARK: Detail

    @ViewBuilder private var detail: some View {
        if let task = model.selectedTask {
            TaskDetailView(
                task: task, lists: model.listChoices, currentList: model.snapshot.listRef(of: task.id),
                onChange: { model.update($0) }, onMove: { model.move(task, to: $0) },
                onDelete: {
                    model.delete(task)
                    model.selectedTaskID = nil
                }
            )
            .scrollContentBackground(.hidden)
            .background(palette.elevated)
            .id(task.id)
        } else {
            ContentUnavailableView(
                "No task selected", systemImage: "square.dashed", description: Text("Select a task to see its details.")
            )
            .background(palette.elevated)
        }
    }

    // MARK: Counts

    private func openCount(_ list: ListRef) -> Int {
        model.snapshot.tasks(in: list).filter { !$0.isDone }.count
    }

    private var todayCount: Int {
        let rules = PlanningRules()
        return model.snapshot.allTasks.filter(rules.isInToday).count
    }

    private var plannedToday: Effort {
        let rules = PlanningRules()
        return rules.plannedEffort(model.snapshot.allTasks.filter(rules.isInToday))
    }

    private var calendarColors: [String: Color] {
        Dictionary(uniqueKeysWithValues: model.calendars.map { ($0.id, Color(hexString: $0.colorHex)) })
    }

    private var listCounts: [ItemID: Int] {
        Dictionary(uniqueKeysWithValues: model.snapshot.lists.map { ($0.id, openCount(.list($0.id))) })
    }
}

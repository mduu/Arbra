import DesignSystem
import FeatureTasks
import MinaCore
import SwiftUI

/// Where the iOS app can go.
enum MobileRoute: Hashable {
    case today, scheduled, runs, knowledge
    case list(ListRef)
    case task(ItemID)
    case page(ItemID, String)
}

/// The iOS home: capture, the smart views, the lists by group, knowledge and runs.
struct MobileRootView: View {
    @Bindable var model: MobileModel
    @State private var path: [MobileRoute] = []
    @State private var capture = ""
    @State private var newList = ""
    @Environment(\.minaPalette) private var palette

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    TextField("New task in Inbox — “call Anna tomorrow 9:00 #team”", text: $capture)
                        .submitLabel(.done)
                        .onSubmit {
                            model.quickAdd(capture)
                            capture = ""
                        }
                }
                Section {
                    row(
                        "Today", "sun.max",
                        TaskSectionBuilder(snapshot: model.snapshot).today().reduce(0) { $0 + $1.tasks.count }, .today)
                    row("Scheduled", "calendar", nil, .scheduled)
                    row("Inbox", "tray", openCount(.inbox), .list(.inbox))
                }
                ForEach(model.snapshot.groups) { group in
                    let lists = model.snapshot.lists.filter { $0.group == group.id }
                    if !lists.isEmpty {
                        Section(group.title) { ForEach(lists) { listRow($0) } }
                    }
                }
                Section(model.snapshot.groups.isEmpty ? "Lists" : "Other lists") {
                    ForEach(
                        model.snapshot.lists.filter { list in !model.snapshot.groups.contains { $0.id == list.group } }
                    ) { listRow($0) }
                    TextField("New list", text: $newList)
                        .onSubmit {
                            model.addList(newList)
                            newList = ""
                        }
                }
                Section("More") {
                    row("Knowledge", "books.vertical", nil, .knowledge)
                    row("Runs on your Macs", "desktopcomputer", runningCount, .runs)
                }
            }
            .navigationTitle("Mina")
            .refreshable { await model.reload() }
            .onAppear { path = Self.launchRoute().map { [$0] } ?? path }
            .navigationDestination(for: MobileRoute.self) { route in
                MobileDestination(model: model, route: route, path: $path)
            }
        }
        .tint(palette.primary)
        .alert(
            "Something went wrong",
            isPresented: Binding(get: { model.errorMessage != nil }, set: { _ in model.errorMessage = nil })
        ) {
            Button("OK") { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    /// `--open=today|scheduled|runs|knowledge|inbox|<list id>` (screenshots and tests).
    static func launchRoute(_ arguments: [String] = CommandLine.arguments) -> MobileRoute? {
        guard let value = arguments.first(where: { $0.hasPrefix("--open=") })?.dropFirst("--open=".count) else {
            return nil
        }
        switch value {
        case "today": return .today
        case "scheduled": return .scheduled
        case "runs": return .runs
        case "knowledge": return .knowledge
        case "inbox": return .list(.inbox)
        default: return ItemID(String(value)).map { .list(.list($0)) }
        }
    }

    private func row(_ title: String, _ symbol: String, _ count: Int?, _ route: MobileRoute) -> some View {
        NavigationLink(value: route) {
            Label(title, systemImage: symbol).badge(count ?? 0)
        }
    }

    private func listRow(_ list: TaskList) -> some View {
        row(list.title, "list.bullet", openCount(.list(list.id)), .list(.list(list.id)))
    }

    private func openCount(_ list: ListRef) -> Int {
        model.snapshot.tasks(in: list).filter { !$0.isDone }.count
    }

    private var runningCount: Int {
        model.snapshot.statuses.values.filter(\.state.isActive).count
    }
}

import DesignSystem
import FeatureTasks
import MinaCore
import SwiftUI

/// The iOS home on the theme's deep sidebar colour, as the Mac's sidebar: the date, three tiles for the smart views,
/// the lists by group with their open counts, knowledge and what runs on the Macs.
struct MobileHome: View {
    let model: MobileModel
    @State private var newList = ""
    @State private var addingList = false
    @FocusState private var listFieldFocused: Bool
    @Environment(\.minaPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                header
                HStack(spacing: 12) {
                    tile("Today", "sun.max.fill", count: todayCount, route: .today)
                    tile("Scheduled", "calendar", count: scheduledCount, route: .scheduled)
                    tile("Inbox", "tray.fill", count: openCount(.inbox), route: .list(.inbox))
                }
                ForEach(model.snapshot.groups) { group in
                    let lists = model.snapshot.lists.filter { $0.group == group.id }
                    if !lists.isEmpty {
                        section(group.title) {
                            ForEach(Array(lists.enumerated()), id: \.element.id) { listRow($1, $0) }
                        }
                    }
                }
                if ungrouped.isEmpty {
                    addListRow.padding(.top, -14)
                } else {
                    section(model.snapshot.groups.isEmpty ? "Lists" : "Other lists") {
                        ForEach(Array(ungrouped.enumerated()), id: \.element.id) { listRow($1, $0) }
                        addListRow
                    }
                }
                section("More") {
                    navigationRow(.knowledge) {
                        rowLabel("Knowledge", symbol: "books.vertical.fill", color: palette.sbDot2)
                    }
                    navigationRow(.runs) {
                        HStack {
                            rowLabel("Runs on your Macs", symbol: "desktopcomputer", color: palette.sbDot1)
                            Spacer()
                            RunsIndicator(running: runningCount, needsYou: needsYouCount)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 100)
        }
        .background(palette.sidebar.ignoresSafeArea())
        .refreshable { await model.reload() }
        .toolbarVisibility(.hidden, for: .navigationBar)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.subheadline.weight(.medium)).foregroundStyle(palette.sbText2)
            Text("Mina").font(.largeTitle.weight(.bold)).foregroundStyle(palette.sbText)
        }
        .padding(.top, 12)
    }

    private func tile(_ title: String, _ symbol: String, count: Int, route: MobileRoute) -> some View {
        NavigationLink(value: route) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: symbol).font(.title3).foregroundStyle(palette.sbDot1)
                Text("\(count)").font(.title.weight(.bold)).monospacedDigit().foregroundStyle(palette.sbText)
                    .contentTransition(.numericText())
                Text(title).font(.footnote.weight(.semibold)).foregroundStyle(palette.sbText2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(palette.sbSel, in: .rect(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(count)")
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased()).font(.caption.weight(.semibold)).tracking(0.6).foregroundStyle(palette.sbText2)
                .padding(.leading, 4).padding(.bottom, 4)
            content()
        }
    }

    private func listRow(_ list: TaskList, _ index: Int) -> some View {
        navigationRow(.list(.list(list.id))) {
            HStack {
                rowLabel(
                    list.title, symbol: "circle.fill", color: index.isMultiple(of: 2) ? palette.sbDot1 : palette.sbDot2,
                    small: true)
                Spacer()
                let count = openCount(.list(list.id))
                if count > 0 {
                    Text("\(count)").font(.footnote.weight(.semibold)).monospacedDigit()
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(palette.sbBadge, in: .capsule).foregroundStyle(palette.sbBadgeText)
                }
            }
        }
    }

    private func navigationRow<Label: View>(_ route: MobileRoute, @ViewBuilder label: () -> Label) -> some View {
        NavigationLink(value: route) {
            label().padding(.vertical, 11).padding(.horizontal, 4).contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func rowLabel(_ title: String, symbol: String, color: Color, small: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(small ? .system(size: 9) : .body).foregroundStyle(color).frame(width: 22)
            Text(title).font(.body).foregroundStyle(palette.sbText)
        }
    }

    @ViewBuilder private var addListRow: some View {
        if addingList {
            // The field takes the focus at once (the keyboard comes up), shows a readable placeholder on the deep
            // background, and goes away again when it loses the focus empty.
            HStack(spacing: 12) {
                Image(systemName: "plus").foregroundStyle(palette.sbDot1).frame(width: 22)
                TextField("", text: $newList, prompt: Text("List name").foregroundStyle(palette.sbText2))
                    .foregroundStyle(palette.sbText)
                    .focused($listFieldFocused)
                    .submitLabel(.done)
                    .onSubmit(addList)
            }
            .padding(.vertical, 10).padding(.horizontal, 4)
            .onAppear { listFieldFocused = true }
            .onChange(of: listFieldFocused) { _, focused in
                if !focused, newList.trimmingCharacters(in: .whitespaces).isEmpty { addingList = false }
            }
        } else {
            Button {
                addingList = true
            } label: {
                Label("New List", systemImage: "plus").font(.body).foregroundStyle(palette.sbDot1)
                    .padding(.vertical, 10).padding(.horizontal, 4)
            }
        }
    }

    private func addList() {
        let title = newList.trimmingCharacters(in: .whitespaces)
        if !title.isEmpty { model.addList(title) }
        newList = ""
        addingList = false
    }

    private var ungrouped: [TaskList] {
        model.snapshot.lists.filter { list in !model.snapshot.groups.contains { $0.id == list.group } }
    }

    private func openCount(_ list: ListRef) -> Int { model.snapshot.tasks(in: list).filter { !$0.isDone }.count }
    private var todayCount: Int {
        TaskSectionBuilder(snapshot: model.snapshot).today().reduce(0) { $0 + $1.tasks.count }
    }
    private var scheduledCount: Int {
        TaskSectionBuilder(snapshot: model.snapshot).scheduled().reduce(0) { $0 + $1.tasks.count }
    }
    private var runningCount: Int { model.snapshot.statuses.values.filter { $0.state == .running }.count }
    private var needsYouCount: Int { model.snapshot.statuses.values.filter { $0.state == .needsYou }.count }
}

/// What runs on the Macs, quietly: a pulsing dot while something runs, the number that needs you.
struct RunsIndicator: View {
    let running: Int
    let needsYou: Int
    @Environment(\.minaPalette) private var palette

    var body: some View {
        HStack(spacing: 8) {
            if running > 0 {
                Image(systemName: "circle.fill").font(.system(size: 8)).foregroundStyle(palette.sbDot1)
                    .symbolEffect(.pulse, options: .repeating)
                    .accessibilityLabel("\(running) running")
            }
            if needsYou > 0 {
                Label("\(needsYou)", systemImage: "exclamationmark.bubble.fill").font(.footnote.weight(.semibold))
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(palette.warning, in: .capsule).foregroundStyle(.black.opacity(0.85))
                    .accessibilityLabel("\(needsYou) need you")
            }
        }
    }
}

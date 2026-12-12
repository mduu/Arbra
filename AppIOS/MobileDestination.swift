import DesignSystem
import FeatureKnowledge
import FeatureTasks
import MinaCore
import SwiftUI

/// The screen for a route.
struct MobileDestination: View {
    let model: MobileModel
    let route: MobileRoute
    @Binding var path: [MobileRoute]
    @Environment(\.minaPalette) private var palette

    var body: some View {
        switch route {
        case .today:
            MobileToday(model: model) { path.append(.task($0)) }
        case .scheduled:
            MobileTaskList(
                model: model, title: "Scheduled", sections: TaskSectionBuilder(snapshot: model.snapshot).scheduled(),
                addTo: nil)
        case .list(let ref):
            MobileTaskList(
                model: model, title: title(of: ref),
                sections: TaskSectionBuilder(snapshot: model.snapshot).list(ref, showsLater: true),
                addTo: ref)
        case .task(let id):
            if let task = model.snapshot.task(id) {
                TaskDetailView(
                    task: task, lists: model.listChoices, currentList: model.snapshot.listRef(of: id),
                    onChange: { model.update($0) },
                    onMove: { model.move(task, to: $0) },
                    onDelete: {
                        model.delete(task)
                        path.removeLast()
                    }
                )
                .scrollContentBackground(.hidden)
                .background(palette.surface)
                .navigationTitle(task.title)
                .navigationBarTitleDisplayMode(.inline)
            }
        case .knowledge:
            MobileKnowledgeList(model: model)
        case .page(let topicID, let fileName):
            if let page = model.snapshot.topic(topicID)?.pages.first(where: { $0.fileName == fileName }) {
                PageEditorView(page: page, onChange: { model.update($0, in: topicID) }, onDelete: {})
                    .scrollContentBackground(.hidden)
                    .background(palette.surface)
                    .navigationTitle(page.title)
                    .navigationBarTitleDisplayMode(.inline)
            }
        case .runs:
            MobileRunsList(model: model)
        }
    }

    private func title(of ref: ListRef) -> String {
        if case .list(let id) = ref { return model.snapshot.list(id)?.title ?? "List" }
        return "Inbox"
    }
}

/// Tasks in sections on the theme's surface, rows on cards; ticking off gives a light haptic tap.
struct MobileTaskList<Header: View>: View {
    let model: MobileModel
    let title: String
    let sections: [TaskSection]
    let addTo: ListRef?
    @ViewBuilder var header: Header
    @State private var ticks = 0
    @Environment(\.minaPalette) private var palette

    var body: some View {
        List {
            if !(header is EmptyView) {
                Section { header }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            }
            ForEach(sections) { section in
                Section {
                    ForEach(section.tasks) { task in
                        NavigationLink(value: MobileRoute.task(task.id)) {
                            TaskRow(task: task, status: model.statuses[task.id]) {
                                ticks += 1
                                withAnimation(.snappy) { model.toggle(task) }
                            }
                        }
                        .listRowBackground(palette.elevated)
                        .swipeActions {
                            Button("Delete", role: .destructive) { model.delete(task) }
                        }
                    }
                } header: {
                    if let title = section.title {
                        Text(title).font(.footnote.weight(.semibold)).foregroundStyle(palette.text2)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.surface)
        .sensoryFeedback(.success, trigger: ticks)
        .contentMargins(.bottom, 80, for: .scrollContent)
        .overlay {
            if sections.allSatisfy(\.tasks.isEmpty), header is EmptyView {
                ContentUnavailableView(
                    "Nothing here", systemImage: "checklist",
                    description: Text(addTo == nil ? "Tasks with dates show up here." : "Add the first task below."))
            }
        }
        .navigationTitle(title)
        .refreshable { await model.reload() }
    }
}

extension MobileTaskList where Header == EmptyView {
    init(model: MobileModel, title: String, sections: [TaskSection], addTo: ListRef?) {
        self.init(model: model, title: title, sections: sections, addTo: addTo) { EmptyView() }
    }
}

/// Topics and their pages.
struct MobileKnowledgeList: View {
    let model: MobileModel
    @State private var newPage: [ItemID: String] = [:]

    var body: some View {
        List {
            ForEach(model.snapshot.topics) { topic in
                Section(topic.title) {
                    ForEach(topic.pages) { page in
                        NavigationLink(value: MobileRoute.page(topic.id, page.fileName)) {
                            VStack(alignment: .leading) {
                                Text(page.title)
                                if !page.summary.isEmpty {
                                    Text(page.summary).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    TextField(
                        "New page",
                        text: Binding(get: { newPage[topic.id, default: ""] }, set: { newPage[topic.id] = $0 })
                    )
                    .onSubmit {
                        model.addPage(newPage[topic.id, default: ""], to: topic.id)
                        newPage[topic.id] = ""
                    }
                }
            }
        }
        .overlay {
            if model.snapshot.topics.isEmpty {
                ContentUnavailableView(
                    "No Knowledge", systemImage: "books.vertical",
                    description: Text("Topics you create on your Mac show up here."))
            }
        }
        .navigationTitle("Knowledge")
    }
}

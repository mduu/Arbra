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

    var body: some View {
        switch route {
        case .today:
            MobileTaskList(
                model: model, title: "Today", sections: TaskSectionBuilder(snapshot: model.snapshot).today(), addTo: nil
            )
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
                .navigationTitle(task.title)
                .navigationBarTitleDisplayMode(.inline)
            }
        case .knowledge:
            MobileKnowledgeList(model: model)
        case .page(let topicID, let fileName):
            if let page = model.snapshot.topic(topicID)?.pages.first(where: { $0.fileName == fileName }) {
                PageEditorView(page: page, onChange: { model.update($0, in: topicID) }, onDelete: {})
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

/// Tasks in sections, with a capture field when the list takes new tasks.
struct MobileTaskList: View {
    let model: MobileModel
    let title: String
    let sections: [TaskSection]
    let addTo: ListRef?
    @State private var newTask = ""

    var body: some View {
        List {
            if let addTo {
                TextField("New task", text: $newTask)
                    .onSubmit {
                        model.quickAdd(newTask, to: addTo)
                        newTask = ""
                    }
            }
            ForEach(sections) { section in
                Section(section.title ?? "") {
                    ForEach(section.tasks) { task in
                        NavigationLink(value: MobileRoute.task(task.id)) {
                            TaskRow(task: task, status: model.statuses[task.id]) { model.toggle(task) }
                        }
                        .swipeActions {
                            Button("Delete", role: .destructive) { model.delete(task) }
                        }
                    }
                }
            }
        }
        .overlay {
            if sections.allSatisfy(\.tasks.isEmpty), addTo == nil {
                ContentUnavailableView(
                    "Nothing here", systemImage: "checklist", description: Text("Tasks with dates show up here."))
            }
        }
        .navigationTitle(title)
        .refreshable { await model.reload() }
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

/// What runs on the Macs: sessions by state and the latest automation runs, with their results.
struct MobileRunsList: View {
    let model: MobileModel
    @Environment(\.minaPalette) private var palette

    var body: some View {
        let statuses = model.snapshot.statuses.values.sorted { $0.updated > $1.updated }
        List {
            Section("Sessions") {
                ForEach(statuses, id: \.taskID) { status in
                    NavigationLink(value: MobileRoute.task(status.taskID)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.snapshot.task(status.taskID)?.title ?? "Task").lineLimit(1)
                            HStack {
                                Text(status.state.label).foregroundStyle(
                                    status.state == .needsYou ? palette.warning : palette.primary)
                                Text(hostName(status.hostID))
                                Text(status.updated, style: .relative)
                            }
                            .font(.caption)
                            if let question = status.question, status.state == .needsYou {
                                Text(question).font(.caption)
                            }
                        }
                    }
                }
            }
            Section("Automation runs") {
                ForEach(model.snapshot.runs.prefix(20)) { run in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.snapshot.automations.first { $0.id == run.automation }?.title ?? "Automation").font(
                            .headline)
                        Text("\(run.state.label) · \(run.started.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption).foregroundStyle(.secondary)
                        if !run.result.isEmpty {
                            Text(LocalizedStringKey(run.result)).font(.callout).padding(8).aiAccent()
                        }
                    }
                }
            }
        }
        .overlay {
            if statuses.isEmpty, model.snapshot.runs.isEmpty {
                ContentUnavailableView(
                    "Nothing ran yet", systemImage: "desktopcomputer",
                    description: Text("Sessions and automation runs on your Macs show up here."))
            }
        }
        .navigationTitle("Runs")
        .refreshable { await model.reload() }
    }

    private func hostName(_ id: String) -> String {
        model.snapshot.hosts.first { $0.id == id }?.name ?? "a Mac"
    }
}

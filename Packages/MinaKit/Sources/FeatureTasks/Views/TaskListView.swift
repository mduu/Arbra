import MinaCore
import SwiftUI

/// The tasks of one list with a field to add new ones. Pure: data in, closures out.
public struct TaskListView: View {
    let title: String
    let tasks: [TaskItem]
    let emptyText: String
    let onAdd: (String) -> Void
    let onToggle: (TaskItem) -> Void
    let onDelete: (TaskItem) -> Void

    @State private var newTitle = ""
    @State private var showsCompleted = false
    @FocusState private var addFieldFocused: Bool

    public init(
        title: String, tasks: [TaskItem], emptyText: String, onAdd: @escaping (String) -> Void,
        onToggle: @escaping (TaskItem) -> Void, onDelete: @escaping (TaskItem) -> Void
    ) {
        self.title = title
        self.tasks = tasks
        self.emptyText = emptyText
        self.onAdd = onAdd
        self.onToggle = onToggle
        self.onDelete = onDelete
    }

    public var body: some View {
        let open = tasks.filter { !$0.isDone }
        let completed = tasks.filter(\.isDone)
        List {
            Section {
                ForEach(open) { task in
                    row(task)
                }
                addField
            }
            if !completed.isEmpty {
                Section(isExpanded: $showsCompleted) {
                    ForEach(completed) { task in
                        row(task)
                    }
                } header: {
                    Text("Completed (\(completed.count))")
                }
            }
        }
        .overlay {
            if tasks.isEmpty {
                ContentUnavailableView {
                    Label("No tasks", systemImage: "checklist")
                } description: {
                    Text(emptyText)
                } actions: {
                    Button("New Task") { addFieldFocused = true }
                }
                .allowsHitTesting(true)
                .offset(y: 40)
            }
        }
        .navigationTitle(title)
    }

    private func row(_ task: TaskItem) -> some View {
        TaskRow(task: task) { onToggle(task) }
            .contextMenu {
                Button(task.isDone ? "Mark as Not Done" : "Mark as Done") { onToggle(task) }
                Divider()
                Button("Delete", role: .destructive) { onDelete(task) }
            }
    }

    private var addField: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus.circle").font(.title3).foregroundStyle(.secondary)
            TextField("New task", text: $newTitle)
                .textFieldStyle(.plain)
                .focused($addFieldFocused)
                .onSubmit {
                    let title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !title.isEmpty else { return }
                    onAdd(title)
                    newTitle = ""
                    addFieldFocused = true
                }
        }
        .padding(.vertical, 3)
    }
}

#Preview {
    TaskListView(
        title: "Inbox",
        tasks: [
            TaskItem(title: "Buy coffee"), TaskItem(title: "Answer the review", flagged: true),
            TaskItem(title: "Old thing", done: Date()),
        ],
        emptyText: "Tasks you capture land here.", onAdd: { _ in }, onToggle: { _ in }, onDelete: { _ in }
    )
    .frame(width: 520, height: 400)
}

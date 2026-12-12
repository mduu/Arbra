import FeatureContext
import FeatureKnowledge
import MinaCore
import SwiftUI

/// Detail panes of the knowledge and context screens, and the list of unreadable files.
extension RootView {
    @ViewBuilder var knowledgeDetail: some View {
        switch model.knowledgeSelection {
        case .topic(let id):
            if let topic = model.snapshot.topic(id) {
                TopicEditorView(topic: topic) { model.update($0) }.id(id)
            }
        case .page(let id, let fileName):
            if let page = model.snapshot.topic(id)?.pages.first(where: { $0.fileName == fileName }) {
                PageEditorView(
                    page: page, onChange: { model.update($0, in: id) }, onDelete: { model.deletePage(fileName, in: id) }
                )
                .id(fileName)
            }
        case .memory(let id, let fileName):
            if let entry = model.snapshot.topic(id)?.memory.first(where: { $0.fileName == fileName }) {
                MemoryEntryView(
                    entry: entry, sourceTitle: entry.source.flatMap(model.snapshot.task)?.title,
                    onDelete: { model.deleteMemory(fileName, in: id) })
            }
        case nil:
            ContentUnavailableView(
                "No page selected", systemImage: "books.vertical",
                description: Text("Select a topic or a page to edit it."))
        }
    }

    @ViewBuilder var contextDetail: some View {
        if let context = model.selectedContext {
            ContextEditorView(
                context: context, topics: model.snapshot.topics, hosts: model.hostChoices,
                onChange: { model.update($0) },
                onAddLocalRepository: { model.addLocalRepository(to: context) },
                onAddDocument: { model.addDocument(to: context) },
                onDelete: { model.deleteContext(context) }
            )
            .id(context.id)
        } else {
            ContentUnavailableView(
                "No context selected", systemImage: "square.stack.3d.up",
                description: Text("Select a context to edit its repositories, knowledge, notes and host."))
        }
    }

    var problemList: some View {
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
}

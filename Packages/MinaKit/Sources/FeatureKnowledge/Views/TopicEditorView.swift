import DesignSystem
import MinaCore
import SwiftUI

/// Edits a topic's title, summary and tags and shows the index sessions see first.
/// Pure: the topic in, every change out through `onChange`.
public struct TopicEditorView: View {
    let topic: KnowledgeTopic
    let onChange: (KnowledgeTopic) -> Void

    @Environment(\.minaPalette) private var palette
    @State private var title = ""
    @State private var summary = ""
    @State private var tagsText = ""

    public init(topic: KnowledgeTopic, onChange: @escaping (KnowledgeTopic) -> Void) {
        self.topic = topic
        self.onChange = onChange
    }

    public var body: some View {
        Form {
            Section {
                TextField("Title", text: $title, prompt: Text("Title"))
                    .labelsHidden()
                    .font(.title2.weight(.semibold))
                    .textFieldStyle(.plain)
                    .onSubmit(commit)
            }
            Section {
                TextField("Summary", text: $summary, prompt: Text("One line about the topic"))
                    .onSubmit(commit)
                TextField("Tags", text: $tagsText, prompt: Text("comma separated"))
                    .onSubmit(commit)
            }
            Section("Index") {
                if topic.pages.isEmpty {
                    Text("No pages yet. Add one from the outline.").foregroundStyle(palette.text2)
                } else {
                    Text(topic.index)
                        .font(.callout.monospaced())
                        .foregroundStyle(palette.text)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Text(
                    "Sessions see this index first, one line per page from its summary, and read only the pages they need."
                )
                .font(.caption)
                .foregroundStyle(palette.text2)
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: syncFields)
        .onChange(of: topic) { old, new in
            if old.id != new.id {
                syncFields()
                return
            }
            if title == old.title { title = new.title }
            if summary == old.summary { summary = new.summary }
            if KnowledgeText.list(tagsText) == old.tags { tagsText = new.tags.joined(separator: ", ") }
        }
        .onDisappear(perform: commit)
    }

    private func commit() {
        var updated = topic
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTitle.isEmpty { updated.title = trimmedTitle }
        updated.summary = KnowledgeText.oneLine(summary)
        updated.tags = KnowledgeText.list(tagsText)
        if updated != topic { onChange(updated) }
    }

    private func syncFields() {
        title = topic.title
        summary = topic.summary
        tagsText = topic.tags.joined(separator: ", ")
    }
}

#Preview("Topic") {
    TopicEditorView(topic: KnowledgeFixtures.payments, onChange: { _ in })
        .frame(width: 480, height: 460)
}

#Preview("No pages") {
    TopicEditorView(topic: KnowledgeFixtures.feed, onChange: { _ in })
        .frame(width: 480, height: 400)
}

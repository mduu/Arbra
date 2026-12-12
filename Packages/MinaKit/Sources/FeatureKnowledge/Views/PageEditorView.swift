import DesignSystem
import MinaCore
import SwiftUI

/// Edits a knowledge page: title, summary for the index, tags, related pages and the body.
/// Pure: the page in, every change out through `onChange`.
public struct PageEditorView: View {
    let page: KnowledgePage
    let onChange: (KnowledgePage) -> Void
    let onDelete: () -> Void

    @Environment(\.minaPalette) private var palette
    @State private var title = ""
    @State private var summary = ""
    @State private var tagsText = ""
    @State private var relatedText = ""
    @State private var bodyText = ""

    public init(page: KnowledgePage, onChange: @escaping (KnowledgePage) -> Void, onDelete: @escaping () -> Void) {
        self.page = page
        self.onChange = onChange
        self.onDelete = onDelete
    }

    public var body: some View {
        Form {
            Section {
                TextField("Title", text: $title, prompt: Text("Title"))
                    .labelsHidden()
                    .font(.title2.weight(.semibold))
                    .textFieldStyle(.plain)
                    .onSubmit(commitFields)
                if let updated = page.updated {
                    LabeledContent("Updated", value: KnowledgeText.format(updated))
                }
            }
            Section {
                TextField("Summary", text: $summary, prompt: Text("One line about the page"))
                    .onSubmit(commitFields)
                Text("One line. It feeds the topic's index, which sessions read first.")
                    .font(.caption)
                    .foregroundStyle(palette.text2)
                TextField("Tags", text: $tagsText, prompt: Text("comma separated"))
                    .onSubmit(commitFields)
                TextField("Related", text: $relatedText, prompt: Text("page file names, comma separated"))
                    .onSubmit(commitFields)
                    .help("Pages of the same topic a session should read along with this one")
            }
            Section {
                TextEditor(text: $bodyText)
                    .font(.body)
                    .frame(minHeight: 220)
                    .scrollContentBackground(.hidden)
                    .onChange(of: bodyText) { _, value in
                        if value != page.body { change { $0.body = value } }
                    }
                if bodyText.utf8.count > KnowledgePage.maximumBytes {
                    Label(
                        "Pages should stay under 20 KB (now \(KnowledgeText.size(of: bodyText))). Split it into smaller pages.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.callout)
                    .foregroundStyle(palette.warning)
                }
            } header: {
                Text("Page")
            } footer: {
                Text("Markdown, \(KnowledgeText.size(of: bodyText)).").font(.caption).foregroundStyle(palette.text2)
            }
            Section {
                Button("Delete Page", role: .destructive, action: onDelete)
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: syncFields)
        .onChange(of: page) { old, new in
            if old.id != new.id {
                syncFields()
                return
            }
            if title == old.title { title = new.title }
            if summary == old.summary { summary = new.summary }
            if bodyText == old.body { bodyText = new.body }
            if KnowledgeText.list(tagsText) == old.tags { tagsText = new.tags.joined(separator: ", ") }
            if KnowledgeText.list(relatedText) == old.related { relatedText = new.related.joined(separator: ", ") }
        }
        .onDisappear(perform: commitFields)
    }

    private func change(_ edit: (inout KnowledgePage) -> Void) {
        var updated = page
        edit(&updated)
        if updated != page { onChange(updated) }
    }

    private func commitFields() {
        change { page in
            let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedTitle.isEmpty { page.title = trimmedTitle }
            page.summary = KnowledgeText.oneLine(summary)
            page.tags = KnowledgeText.list(tagsText)
            page.related = KnowledgeText.list(relatedText)
        }
    }

    private func syncFields() {
        title = page.title
        summary = page.summary
        tagsText = page.tags.joined(separator: ", ")
        relatedText = page.related.joined(separator: ", ")
        bodyText = page.body
    }
}

#Preview("Page") {
    PageEditorView(page: KnowledgeFixtures.refunds, onChange: { _ in }, onDelete: {})
        .frame(width: 480, height: 640)
}

#Preview("Too large") {
    PageEditorView(
        page: KnowledgePage(
            title: "Everything", summary: "Too much in one page.", fileName: "everything",
            body: String(repeating: "A long paragraph about everything. ", count: 700)),
        onChange: { _ in }, onDelete: {}
    )
    .frame(width: 480, height: 640)
}

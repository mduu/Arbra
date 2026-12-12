import FeatureTasks
import MinaCore
import SwiftUI

/// Quick capture (specs/ux_design.md §2): type a task, Return adds it to the Inbox.
/// Plain-word dates become the due date (`tomorrow 9:00`), `!` flags, `#tag` tags.
struct QuickCaptureView: View {
    let model: AppModel
    var onDone: () -> Void = {}
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Color.accentColor)
                TextField("New task in Inbox", text: $text)
                    .textFieldStyle(.plain)
                    .font(.title3)
                    .focused($focused)
                    .onSubmit(add)
            }
            Text(hint).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(16)
        .frame(width: 460)
        .onAppear { focused = true }
        .onExitCommand(perform: onDone)
    }

    private var hint: String {
        guard !text.isEmpty else { return "Try: Call the bank tomorrow 9:00 #admin !" }
        let entry = QuickEntry.parse(text)
        var parts = ["“\(entry.title)”"]
        if let due = entry.due { parts.append("due " + DueFormat.text(due)) }
        if entry.flagged { parts.append("flagged") }
        if !entry.tags.isEmpty { parts.append(entry.tags.map { "#" + $0 }.joined(separator: " ")) }
        return parts.joined(separator: " · ")
    }

    private func add() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        model.quickAdd(trimmed)
        text = ""
        onDone()
    }
}

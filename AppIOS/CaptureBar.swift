import DesignSystem
import MinaCore
import SwiftUI

/// The capture field floating at the bottom of every list: adds to the list in view (the Inbox elsewhere), with
/// plain-word dates, `!` and `#tags` understood.
struct CaptureBar: View {
    let target: ListRef
    let targetName: String
    let onAdd: (String, ListRef) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool
    @Environment(\.minaPalette) private var palette

    var body: some View {
        HStack(spacing: 10) {
            TextField("New task in \(targetName)", text: $text)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(add)
            Button(action: add) {
                Image(systemName: "arrow.up.circle.fill").font(.title2)
                    .foregroundStyle(text.isEmpty ? palette.text2.opacity(0.5) : palette.primary)
            }
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            .accessibilityLabel("Add Task")
        }
        .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 8)
        .glassEffect(.regular.tint(palette.elevated.opacity(0.55)).interactive(), in: .capsule)
        .padding(.horizontal, 16).padding(.bottom, 6)
        .sensoryFeedback(.success, trigger: text.isEmpty)
    }

    private func add() {
        let entry = text.trimmingCharacters(in: .whitespaces)
        guard !entry.isEmpty else { return }
        onAdd(entry, target)
        text = ""
    }
}

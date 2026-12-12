import DesignSystem
import MinaCore
import SwiftUI

/// The capture field floating at the bottom of every list: adds to the list in view (the Inbox elsewhere), with
/// plain-word dates, `!` and `#tags` understood. It keeps the focus for the next task, and says where a task went
/// when that is not the list in view.
struct CaptureBar: View {
    let targetName: String
    /// "Added to Inbox" after adding, where the new task does not show in the list in view.
    let confirmation: String?
    /// Adds the text; returns false when nothing could be added (the text stays).
    let onAdd: (String) -> Bool
    @State private var text = ""
    @State private var added = 0
    @State private var showsConfirmation = false
    @FocusState private var focused: Bool
    @Environment(\.minaPalette) private var palette

    var body: some View {
        VStack(spacing: 6) {
            if showsConfirmation, let confirmation {
                Label(confirmation, systemImage: "checkmark.circle.fill")
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .glassEffect(.regular, in: .capsule)
                    .foregroundStyle(palette.text)
                    .transition(.opacity)
            }
            HStack(spacing: 10) {
                TextField("New task in \(targetName)", text: $text)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit(add)
                Button(action: add) {
                    Image(systemName: "arrow.up.circle.fill").font(.title2)
                        .foregroundStyle(isEmpty ? palette.text2.opacity(0.5) : palette.primary)
                }
                .disabled(isEmpty)
                .accessibilityLabel("Add Task")
            }
            .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 8)
            .glassEffect(.regular.tint(palette.elevated.opacity(0.55)).interactive(), in: .capsule)
        }
        .padding(.horizontal, 16).padding(.bottom, 6)
        .sensoryFeedback(.success, trigger: added)
        .animation(.easeOut(duration: 0.2), value: showsConfirmation)
    }

    private var isEmpty: Bool { text.trimmingCharacters(in: .whitespaces).isEmpty }

    private func add() {
        let entry = text.trimmingCharacters(in: .whitespaces)
        guard !entry.isEmpty, onAdd(entry) else { return }
        text = ""
        added += 1
        focused = true
        guard confirmation != nil else { return }
        showsConfirmation = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            showsConfirmation = false
        }
    }
}

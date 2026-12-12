import DesignSystem
import MinaCore
import SwiftUI

/// The named contexts with a summary line each and a field to add one. Pure: data in, closures out.
public struct ContextListView: View {
    let contexts: [ContextItem]
    @Binding var selection: ItemID?
    let hostNames: [String: String]
    let onAdd: (String) -> Void

    @Environment(\.minaPalette) private var palette
    @State private var newName = ""
    @FocusState private var addFieldFocused: Bool

    /// - Parameter hostNames: display names by host id, for the summary line.
    public init(
        contexts: [ContextItem], selection: Binding<ItemID?>, hostNames: [String: String] = [:],
        onAdd: @escaping (String) -> Void
    ) {
        self.contexts = contexts
        _selection = selection
        self.hostNames = hostNames
        self.onAdd = onAdd
    }

    public var body: some View {
        List(selection: $selection) {
            Section {
                ForEach(contexts) { context in
                    VStack(alignment: .leading, spacing: 2) {
                        // Hierarchical styles, not palette text colours: a selected row turns them light on the
                        // accent selection (fixed dark text was unreadable there).
                        Text(context.name).foregroundStyle(.primary)
                        Text(ContextEditing.summary(of: context, hostNames: hostNames))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .padding(.vertical, 2)
                    .tag(context.id)
                }
            }
            Section { addField }
        }
        .overlay {
            if contexts.isEmpty {
                ContentUnavailableView {
                    Label("No Contexts", systemImage: "square.stack.3d.up")
                } description: {
                    Text("A context bundles repositories, knowledge, notes and a host; lists and tasks inherit it.")
                } actions: {
                    Button("New Context") { addFieldFocused = true }
                }
                .offset(y: 40)
            }
        }
    }

    private var addField: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus.circle").font(.title3).foregroundStyle(palette.text2)
            TextField("New context", text: $newName)
                .textFieldStyle(.plain)
                .focused($addFieldFocused)
                .onSubmit {
                    let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty else { return }
                    onAdd(name)
                    newName = ""
                }
        }
        .padding(.vertical, 3)
    }
}

#Preview("Contexts") {
    @Previewable @State var selection: ItemID?
    ContextListView(
        contexts: [ContextFixtures.team, ContextFixtures.personal], selection: $selection,
        hostNames: ["h7pc3m2a": "Studio Mac"], onAdd: { _ in }
    )
    .frame(width: 280, height: 320)
}

#Preview("Empty") {
    @Previewable @State var selection: ItemID?
    ContextListView(contexts: [], selection: $selection, onAdd: { _ in })
        .frame(width: 280, height: 320)
}

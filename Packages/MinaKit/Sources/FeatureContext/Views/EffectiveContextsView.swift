import DesignSystem
import MinaCore
import SwiftUI

/// A context in effect at one level, with the level it comes from.
public struct EffectiveContextEntry: Identifiable, Hashable, Sendable {
    public var id: ItemID
    public var name: String
    public var origin: ContextOrigin

    public init(id: ItemID, name: String, origin: ContextOrigin) {
        self.id = id
        self.name = name
        self.origin = origin
    }
}

/// The effective contexts of a task, list or group, each with its origin, and the host they run on. Rows for a
/// `Section` of a grouped `Form`. Pure: data in, closures out. Removing an inherited context records a removal.
public struct EffectiveContextsView: View {
    let entries: [EffectiveContextEntry]
    let available: [(id: ItemID, name: String)]
    let host: String?
    let hostConflict: [String]
    let onAdd: (ItemID) -> Void
    let onRemove: (ItemID) -> Void

    @Environment(\.minaPalette) private var palette

    /// - Parameters:
    ///   - host: the name of the host the contexts run on, if any.
    ///   - hostConflict: the names of the hosts when contexts on the same level name different ones.
    public init(
        entries: [EffectiveContextEntry], available: [(id: ItemID, name: String)], host: String? = nil,
        hostConflict: [String] = [], onAdd: @escaping (ItemID) -> Void, onRemove: @escaping (ItemID) -> Void
    ) {
        self.entries = entries
        self.available = available
        self.host = host
        self.hostConflict = hostConflict
        self.onAdd = onAdd
        self.onRemove = onRemove
    }

    public var body: some View {
        Group {
            if entries.isEmpty {
                Text("No context yet. Add one so sessions know what to work on and where.")
                    .font(.callout)
                    .foregroundStyle(palette.text2)
            }
            ForEach(entries) { entry in
                HStack {
                    Image(systemName: "square.stack.3d.up").foregroundStyle(palette.text2)
                    Text(entry.name).foregroundStyle(palette.text)
                    Spacer()
                    Text(entry.origin.label)
                        .font(.caption)
                        .foregroundStyle(entry.origin == .task ? palette.primary : palette.text2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(palette.tint, in: .capsule)
                    Button {
                        onRemove(entry.id)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(palette.text2)
                    .help(
                        entry.origin == .task
                            ? "Remove \(entry.name)"
                            : "Remove \(entry.name) here; it stays where it is inherited \(entry.origin.label)")
                }
            }
            if !hostConflict.isEmpty {
                Label(
                    "Contexts name different hosts: \(hostConflict.joined(separator: ", "))",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .foregroundStyle(palette.warning)
                .font(.callout)
            } else if let host {
                Label("Runs on \(host)", systemImage: "desktopcomputer")
                    .foregroundStyle(palette.text2)
                    .font(.callout)
            }
            Menu("Add Context") {
                ForEach(addable, id: \.id) { item in
                    Button(item.name) { onAdd(item.id) }
                }
            }
            .fixedSize()
            .disabled(addable.isEmpty)
            .help(addable.isEmpty ? "Every context is already in effect" : "Add a context")
        }
    }

    private var addable: [(id: ItemID, name: String)] {
        available.filter { item in !entries.contains { $0.id == item.id } }
    }
}

#Preview("Task contexts") {
    let team = ContextFixtures.team
    Form {
        Section("Contexts") {
            EffectiveContextsView(
                entries: [
                    EffectiveContextEntry(id: ContextFixtures.personal.id, name: "Personal", origin: .personal),
                    EffectiveContextEntry(id: team.id, name: team.name, origin: .list),
                ],
                available: [(team.id, team.name), (ItemID.random(), "Side project")], host: "Studio Mac",
                onAdd: { _ in }, onRemove: { _ in })
        }
        Section("Conflict") {
            EffectiveContextsView(
                entries: [EffectiveContextEntry(id: team.id, name: team.name, origin: .task)], available: [],
                hostConflict: ["MacBook", "Studio Mac"], onAdd: { _ in }, onRemove: { _ in })
        }
        Section("Empty") {
            EffectiveContextsView(
                entries: [], available: [(team.id, team.name)], onAdd: { _ in }, onRemove: { _ in })
        }
    }
    .formStyle(.grouped)
    .frame(width: 440, height: 520)
}

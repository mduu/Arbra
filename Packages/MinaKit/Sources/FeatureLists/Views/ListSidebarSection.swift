import DesignSystem
import MinaCore
import SwiftUI

/// Sidebar entries for groups and their lists. Pure: data in, closures out; selection by tag `SidebarItem.list`.
/// A list moves into a group by dragging it onto the group (its title or one of its lists), out of every group by
/// dragging it onto *Lists*, or with *Move to Group* in its context menu.
public struct ListSidebarSection: View {
    let groups: [ListGroup]
    let lists: [TaskList]
    let counts: [ItemID: Int]
    let onListSettings: (TaskList) -> Void
    let onGroupSettings: (ListGroup) -> Void
    let onMove: (TaskList, ItemID?) -> Void
    let onDeleteList: (TaskList) -> Void
    let onDeleteGroup: (ListGroup) -> Void

    public init(
        groups: [ListGroup], lists: [TaskList], counts: [ItemID: Int],
        onListSettings: @escaping (TaskList) -> Void = { _ in },
        onGroupSettings: @escaping (ListGroup) -> Void = { _ in },
        onMove: @escaping (TaskList, ItemID?) -> Void = { _, _ in },
        onDeleteList: @escaping (TaskList) -> Void = { _ in },
        onDeleteGroup: @escaping (ListGroup) -> Void = { _ in }
    ) {
        self.onDeleteList = onDeleteList
        self.onDeleteGroup = onDeleteGroup
        self.groups = groups
        self.lists = lists
        self.counts = counts
        self.onListSettings = onListSettings
        self.onGroupSettings = onGroupSettings
        self.onMove = onMove
    }

    @Environment(\.minaPalette) private var palette

    public var body: some View {
        let ungrouped = lists.filter { list in list.group == nil || !groups.contains { $0.id == list.group } }
        if !ungrouped.isEmpty || !groups.isEmpty {
            Section {
                if ungrouped.isEmpty {
                    Text("Drop a list here to take it out of its group").foregroundStyle(palette.sbText2).font(.callout)
                        .dropDestination(for: String.self) { ids, _ in move(ids, to: nil) }
                }
                ForEach(ungrouped) { row($0, group: nil) }
            } header: {
                Text("Lists").dropDestination(for: String.self) { ids, _ in move(ids, to: nil) }
            }
        }
        ForEach(groups) { group in
            Section {
                let members = lists.filter { $0.group == group.id }
                if members.isEmpty {
                    Text("Drag a list here").foregroundStyle(palette.sbText2).font(.callout)
                        .dropDestination(for: String.self) { ids, _ in move(ids, to: group.id) }
                }
                ForEach(members) { row($0, group: group.id) }
            } header: {
                Text(group.title)
                    .dropDestination(for: String.self) { ids, _ in move(ids, to: group.id) }
                    .contextMenu {
                        Button("Group Settings…") { onGroupSettings(group) }
                        Divider()
                        Button("Delete Group…", role: .destructive) { onDeleteGroup(group) }
                    }
            }
        }
    }

    private func row(_ list: TaskList, group: ItemID?) -> some View {
        SidebarLabel(list.title, systemImage: "list.bullet")
            .badge(counts[list.id] ?? 0)
            .tag(SidebarItem.list(list.id))
            .draggable(list.id.rawValue)
            .dropDestination(for: String.self) { ids, _ in move(ids, to: group) }
            .contextMenu {
                Button("List Settings…") { onListSettings(list) }
                if !groups.isEmpty {
                    Menu("Move to Group") {
                        ForEach(groups) { target in
                            Button(target.title) { onMove(list, target.id) }.disabled(list.group == target.id)
                        }
                        Divider()
                        Button("No Group") { onMove(list, nil) }.disabled(list.group == nil)
                    }
                }
                Divider()
                Button("Delete List…", role: .destructive) { onDeleteList(list) }
            }
    }

    /// Moves the dragged lists (their ids) into `group`; true when one of them moved.
    private func move(_ ids: [String], to group: ItemID?) -> Bool {
        let moving = ids.compactMap { id in lists.first { $0.id.rawValue == id } }.filter { $0.group != group }
        for list in moving { onMove(list, group) }
        return !moving.isEmpty
    }
}

/// What the sidebar can select.
public enum SidebarItem: Hashable, Sendable {
    case needsYou
    case today
    case scheduled
    case inbox
    case list(ItemID)
    case knowledge
    case contexts
    case hosts
    case automations
}

#Preview {
    List {
        ListSidebarSection(
            groups: [ListGroup(title: "Work")],
            lists: [TaskList(title: "Personal", folder: "personal")],
            counts: [:])
    }
    .frame(width: 240, height: 300)
}

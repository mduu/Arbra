import DesignSystem
import MinaCore
import SwiftUI

/// Sidebar entries for groups and their lists. Pure: data in; selection by tag `SidebarItem.list`.
public struct ListSidebarSection: View {
    let groups: [ListGroup]
    let lists: [TaskList]
    let counts: [ItemID: Int]
    let onListSettings: (TaskList) -> Void
    let onGroupSettings: (ListGroup) -> Void

    public init(
        groups: [ListGroup], lists: [TaskList], counts: [ItemID: Int],
        onListSettings: @escaping (TaskList) -> Void = { _ in },
        onGroupSettings: @escaping (ListGroup) -> Void = { _ in }
    ) {
        self.groups = groups
        self.lists = lists
        self.counts = counts
        self.onListSettings = onListSettings
        self.onGroupSettings = onGroupSettings
    }

    public var body: some View {
        let ungrouped = lists.filter { list in list.group == nil || !groups.contains { $0.id == list.group } }
        if !ungrouped.isEmpty {
            Section("Lists") {
                ForEach(ungrouped) { row($0) }
            }
        }
        ForEach(groups) { group in
            Section {
                let members = lists.filter { $0.group == group.id }
                if members.isEmpty {
                    Text("No lists yet").foregroundStyle(.secondary).font(.callout)
                }
                ForEach(members) { row($0) }
            } header: {
                Text(group.title)
                    .contextMenu { Button("Group Settings…") { onGroupSettings(group) } }
            }
        }
    }

    private func row(_ list: TaskList) -> some View {
        SidebarLabel(list.title, systemImage: "list.bullet")
            .badge(counts[list.id] ?? 0)
            .tag(SidebarItem.list(list.id))
            .contextMenu { Button("List Settings…") { onListSettings(list) } }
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

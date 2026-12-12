import MinaCore
import SwiftUI

/// Sidebar entries for groups and their lists. Pure: data in; selection by tag `SidebarItem.list`.
public struct ListSidebarSection: View {
    let groups: [ListGroup]
    let lists: [TaskList]
    let counts: [ItemID: Int]

    public init(groups: [ListGroup], lists: [TaskList], counts: [ItemID: Int]) {
        self.groups = groups
        self.lists = lists
        self.counts = counts
    }

    public var body: some View {
        let ungrouped = lists.filter { list in list.group == nil || !groups.contains { $0.id == list.group } }
        if !ungrouped.isEmpty {
            Section("Lists") {
                ForEach(ungrouped) { row($0) }
            }
        }
        ForEach(groups) { group in
            Section(group.title) {
                let members = lists.filter { $0.group == group.id }
                if members.isEmpty {
                    Text("No lists yet").foregroundStyle(.secondary).font(.callout)
                }
                ForEach(members) { row($0) }
            }
        }
    }

    private func row(_ list: TaskList) -> some View {
        Label(list.title, systemImage: "list.bullet")
            .badge(counts[list.id] ?? 0)
            .tag(SidebarItem.list(list.id))
    }
}

/// What the sidebar can select.
public enum SidebarItem: Hashable, Sendable {
    case needsYou
    case today
    case scheduled
    case inbox
    case list(ItemID)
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

import MinaCore
import Testing

@testable import FeatureLists

@Test func sidebarItemsCompareByList() throws {
    let id = try #require(ItemID("7k3m9pqa"))
    #expect(SidebarItem.list(id) == .list(id))
    #expect(SidebarItem.inbox != .today)
}

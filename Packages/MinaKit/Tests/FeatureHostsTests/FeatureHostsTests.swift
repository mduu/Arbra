import Testing

@testable import FeatureHosts

@Test func thisMacFirstThenOnlineThenByName() {
    func row(_ name: String, online: Bool, this: Bool = false) -> HostRowData {
        HostRowData(id: name, name: name, isOnline: online, isThisMac: this, lastSeen: nil, agents: [], work: [])
    }
    let sorted = HostRowData.sortedForDisplay([
        row("studio", online: false), row("air", online: true), row("pro", online: true, this: true),
        row("Mini", online: true),
    ])
    #expect(sorted.map(\.name) == ["pro", "air", "Mini", "studio"])
}

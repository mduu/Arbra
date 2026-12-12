import Testing

@testable import FeatureHosts

@Test func rowDataKeepsItsWork() {
    let row = HostRowData(
        id: "a", name: "Mac", isOnline: true, isThisMac: true, lastSeen: nil, agents: [], work: ["Task · Running"])
    #expect(row.work.count == 1)
}

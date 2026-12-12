import Foundation
import MinaCore
import Testing

@testable import MinaStore

struct AutomationCronTests {
    @Test func readsTheEarlierFormAndWritesCron() async throws {
        let container = TemporaryContainer()
        try container.write(
            "---\nid: r5j8d2nw\ntitle: Alerts\ntask: a3v7t9pk\ntrigger:\n  schedule:\n    days: [tue, thu]\n"
                + "    every: 2h\n    from: \"08:00\"\n    until: \"15:00\"\nenabled: true\n---\n",
            to: "automations/alerts-r5j8d2nw.md")
        let snapshot = try await container.store.load()
        var automation = try #require(snapshot.automations.first)
        #expect(automation.schedule.crons.map(\.description) == ["0 8-14/2 * * 2,4"])
        automation.schedule = Schedule(spec: ScheduleSpec(times: Array(stride(from: 480, through: 1080, by: 30))))
        try await container.store.update(automation)
        let text = try container.read("automations/alerts-r5j8d2nw.md")
        #expect(text.contains("cron: [0 8-18 * * *, 30 8-17 * * *]"))
        #expect(!text.contains("schedule:"))
        let reloaded = try await container.store.load()
        #expect(reloaded.automations.first?.schedule == automation.schedule)
    }

    @Test func oneCronLineIsAPlainValue() async throws {
        let container = TemporaryContainer()
        try container.write(
            "---\nid: r5j8d2nw\ntitle: Weekdays\ntask: a3v7t9pk\ntrigger:\n  cron: \"0 8 * * 1-5\"\n---\n",
            to: "automations/weekdays-r5j8d2nw.md")
        let snapshot = try await container.store.load()
        #expect(snapshot.automations.first?.schedule.summary == "Weekdays at 08:00")
    }
}

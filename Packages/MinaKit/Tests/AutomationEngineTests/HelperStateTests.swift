import Foundation
import MinaCore
import Testing

@testable import AutomationEngine

struct HelperStateTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Zurich") ?? .current
        return calendar
    }()

    /// Regression: an automation of another Mac made every helper pass load the whole container for six hours.
    @Test func skippedUntilTheNextScheduledTime() throws {
        let automation = Automation(
            id: try #require(ItemID("r5j8d2nw")), title: "Alerts", task: try #require(ItemID("a3v7t9pk")),
            schedule: Schedule(at: (8, 0)))
        let morning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 8, minute: 5)) ?? Date()
        var state = HelperState()
        #expect(state.unchecked([automation], now: morning, calendar: calendar).count == 1)
        state.remember(notRunnable: [automation], now: morning, calendar: calendar)
        #expect(state.unchecked([automation], now: morning.addingTimeInterval(3600), calendar: calendar).isEmpty)
        let nextDay = morning.addingTimeInterval(24 * 3600)
        #expect(state.unchecked([automation], now: nextDay, calendar: calendar).count == 1)
    }
}

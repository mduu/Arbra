import Foundation
import Testing

@testable import MinaCore

struct ScheduleTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Zurich") ?? .current
        return calendar
    }()

    func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)) ?? Date()
    }

    @Test func weekdaysAtEight() {
        let schedule = Schedule(days: [1, 2, 3, 4, 5], at: (8, 0))
        #expect(schedule.next(after: date(16, 7), calendar: calendar) == date(16, 8))  // Wednesday
        #expect(schedule.next(after: date(18, 9), calendar: calendar) == date(21, 8))  // Friday → Monday
        #expect(schedule.previous(before: date(19, 12), calendar: calendar) == date(18, 8))  // Saturday → Friday
        #expect(schedule.summary == "Weekdays at 08:00")
    }

    @Test func everyThirtyMinutesWithinHours() {
        let schedule = Schedule(everyMinutes: 30, from: (8, 0), until: (18, 0))
        #expect(schedule.next(after: date(16, 8, 10), calendar: calendar) == date(16, 8, 30))
        #expect(schedule.next(after: date(16, 18, 5), calendar: calendar) == date(17, 8))
        #expect(schedule.summary == "Every day, every 30 min, 08:00–18:00")
    }

    @Test func runIDs() throws {
        let id = try #require(ItemID("r5j8d2nw"))
        #expect(AutomationRun.makeID(automation: id, at: date(11, 8), calendar: calendar) == "2026-12-11-0800-r5j8d2nw")
    }
}

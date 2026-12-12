import Foundation
import Testing

@testable import MinaCore

struct CronTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Zurich") ?? .current
        return calendar
    }()

    func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)) ?? Date()
    }

    @Test func theUsersExamples() throws {
        let weekdays = try CronExpression("0 8 * * 1-5")  // Mon–Fri 8:00
        #expect(weekdays.next(after: date(18, 9), calendar: calendar) == date(21, 8))  // Friday → Monday
        let weekend = try CronExpression("0 20 * * sat,sun")
        #expect(weekend.next(after: date(16, 12), calendar: calendar) == date(19, 20))  // Wednesday → Saturday
        let tueThu = try CronExpression("0 8-14/2 * * 2,4")
        #expect(tueThu.next(after: date(15, 8, 30), calendar: calendar) == date(15, 10))  // Tuesday
        #expect(tueThu.next(after: date(15, 14), calendar: calendar) == date(17, 8))  // → Thursday
        #expect(tueThu.previous(before: date(16, 9), calendar: calendar) == date(15, 14))
    }

    @Test func sundayAsZeroOrSevenAndDayFieldsOr() throws {
        #expect(try CronExpression("0 9 * * 0").weekdays == [1])
        #expect(try CronExpression("0 9 * * 7").weekdays == [1])
        // The 1st of the month or any Monday.
        let either = try CronExpression("0 9 1 * mon")
        #expect(either.next(after: date(29, 10), calendar: calendar) == date(1, 9).addingTimeInterval(31 * 86_400))
    }

    @Test func errorsNameTheField() {
        #expect(throws: CronExpression.ParseError.fieldCount(4)) { try CronExpression("0 8 * *") }
        #expect(throws: CronExpression.ParseError.invalid(field: "hour", value: "25")) {
            try CronExpression("0 25 * * *")
        }
        #expect(throws: CronExpression.ParseError.invalid(field: "minute", value: "*/0")) {
            try CronExpression("*/0 8 * * *")
        }
    }
}

struct ScheduleSpecTests {
    @Test func builderToCronAndBack() throws {
        // Tue + Thu, 8–15 every two hours: one cron line.
        let tueThu = ScheduleSpec(days: [2, 4], times: [480, 600, 720, 840])
        #expect(tueThu.crons.map(\.description) == ["0 8-14/2 * * 2,4"])
        #expect(ScheduleSpec(crons: tueThu.crons) == tueThu)
        #expect(tueThu.summary == "Tue, Thu, every 2 h, 08:00–14:00")
        // Every 30 min from 8:00 to 18:00 inclusive needs two lines.
        let halfHours = ScheduleSpec(times: Array(stride(from: 480, through: 1080, by: 30)))
        #expect(halfHours.crons.map(\.description) == ["0 8-18 * * *", "30 8-17 * * *"])
        #expect(ScheduleSpec(crons: halfHours.crons) == halfHours)
        // Weekend evenings and several set times.
        #expect(ScheduleSpec(days: [6, 7], times: [1200]).crons.map(\.description) == ["0 20 * * 0,6"])
        let twice = ScheduleSpec(days: [1, 2, 3, 4, 5], times: [480, 1020])
        #expect(twice.summary == "Weekdays at 08:00 and 17:00")
    }

    @Test func cronsTheBuilderCannotShow() throws {
        #expect(ScheduleSpec(crons: [try CronExpression("0 9 1 * *")]) == nil)
        #expect(ScheduleSpec(crons: [try CronExpression("0 9 * * 1"), try CronExpression("0 10 * * 2")]) == nil)
        #expect(Schedule(crons: [try CronExpression("0 9 1 * *")]).summary == "Custom: 0 9 1 * *")
    }
}

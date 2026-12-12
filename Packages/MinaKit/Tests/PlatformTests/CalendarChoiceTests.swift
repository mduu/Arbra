import Foundation
import MinaCore
import Testing

@testable import Platform

struct CalendarChoiceTests {
    /// Regression: the helper took a deliberately empty pick for a first start and used every calendar.
    @Test func anEmptyPickStaysEmpty() throws {
        let defaults = try #require(UserDefaults(suiteName: "mina-test-\(UUID().uuidString)"))
        let calendars = [
            CalendarInfo(id: "work", title: "Work", source: "iCloud", colorHex: "#E07A4F"),
            CalendarInfo(
                id: "holidays", title: "Holidays", source: "Subscribed", colorHex: "#4F8BE0", isSubscribed: true),
        ]
        #expect(CalendarChoice.mine(in: defaults, calendars: calendars) == ["work"])
        defaults.set(true, forKey: CalendarChoice.chosenKey)
        defaults.set([String](), forKey: CalendarChoice.myCalendarsKey)
        #expect(CalendarChoice.mine(in: defaults, calendars: calendars).isEmpty)
    }
}

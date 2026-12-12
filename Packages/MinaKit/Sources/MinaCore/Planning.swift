import Foundation

/// A reminder of a task (`specs/file_formats.md` §4): a fixed moment, or an offset from the due or start date.
public enum Reminder: Hashable, Sendable {
    case at(DateValue)
    /// Offset in seconds from the due date (negative: before), written `-1d`, `-2h`, `-30m`.
    case fromDue(Int)
    /// Offset in seconds from the start date, written `start-30m`.
    case fromStart(Int)

    public init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("start"), let seconds = Self.offset(String(trimmed.dropFirst("start".count))) {
            self = .fromStart(seconds)
        } else if let seconds = Self.offset(trimmed) {
            self = .fromDue(seconds)
        } else if let date = DateValue(trimmed) {
            self = .at(date)
        } else {
            return nil
        }
    }

    public var text: String {
        switch self {
        case .at(let date): return date.text()
        case .fromDue(let seconds): return Self.offsetText(seconds)
        case .fromStart(let seconds): return "start" + Self.offsetText(seconds)
        }
    }

    /// When the reminder fires for a task; date-only anchors count from `dayTime` (hour, minute).
    public func fireDate(
        start: DateValue?, due: DateValue?, dayTime: (hour: Int, minute: Int) = (9, 0), calendar: Calendar = .current
    )
        -> Date?
    {
        func anchor(_ value: DateValue?) -> Date? {
            guard let value else { return nil }
            if value.hasTime { return value.date(in: calendar) }
            return calendar.date(
                bySettingHour: dayTime.hour, minute: dayTime.minute, second: 0, of: value.date(in: calendar))
        }
        switch self {
        case .at(let date): return anchor(date)
        case .fromDue(let seconds): return anchor(due).map { $0.addingTimeInterval(TimeInterval(seconds)) }
        case .fromStart(let seconds): return anchor(start).map { $0.addingTimeInterval(TimeInterval(seconds)) }
        }
    }

    private static func offset(_ text: String) -> Int? {
        guard let sign = text.first, sign == "-" || sign == "+" else { return nil }
        guard let duration = Effort.parseSeconds(String(text.dropFirst()), dayLength: 86_400) else { return nil }
        return sign == "-" ? -duration : duration
    }

    private static func offsetText(_ seconds: Int) -> String {
        (seconds < 0 ? "-" : "+") + Effort.text(seconds: abs(seconds), dayLength: 86_400)
    }
}

/// The effort a task takes, for the user and Claude together (`estimate: 2h`; `1d` is a working day of 8 hours).
public struct Effort: Hashable, Sendable, Comparable {
    public var minutes: Int

    public init(minutes: Int) {
        self.minutes = max(0, minutes)
    }

    public init?(_ text: String) {
        guard let seconds = Self.parseSeconds(text, dayLength: Self.workingDay) else { return nil }
        self.init(minutes: seconds / 60)
    }

    public var text: String { Self.text(seconds: minutes * 60, dayLength: Self.workingDay) }

    public static func < (lhs: Effort, rhs: Effort) -> Bool { lhs.minutes < rhs.minutes }

    /// Eight hours, in seconds.
    public static let workingDay = 8 * 3600

    /// Parses `30m`, `2h`, `1h30m`, `1d`, `2w` into seconds (`d` = `dayLength`, `w` = 5 or 7 days of it).
    static func parseSeconds(_ text: String, dayLength: Int) -> Int? {
        let units: [Character: Int] = [
            "m": 60, "h": 3600, "d": dayLength, "w": dayLength == workingDay ? 5 * dayLength : 7 * dayLength,
        ]
        var total = 0
        var number = ""
        var sawUnit = false
        for character in text.lowercased().trimmingCharacters(in: .whitespaces) {
            if character.isNumber {
                number.append(character)
            } else if let unit = units[character], let value = Int(number) {
                total += value * unit
                number = ""
                sawUnit = true
            } else if character != " " {
                return nil
            }
        }
        guard sawUnit, number.isEmpty else { return nil }
        return total
    }

    static func text(seconds: Int, dayLength: Int) -> String {
        if seconds > 0, seconds % dayLength == 0 { return "\(seconds / dayLength)d" }
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        switch (hours, minutes) {
        case (0, _): return "\(minutes)m"
        case (_, 0): return "\(hours)h"
        default: return "\(hours)h\(minutes)m"
        }
    }
}

/// How a task repeats (`specs/file_formats.md` §4.1).
public struct RepeatRule: Hashable, Sendable {
    public enum Unit: String, Sendable, CaseIterable {
        case day = "d"
        case week = "w"
        case month = "m"
        case year = "y"
    }

    public enum Anchor: String, Sendable {
        /// The next date counts from the due date (every Monday).
        case due
        /// The next date counts from when it was ticked off (two weeks after I last did it).
        case done
    }

    public var count: Int
    public var unit: Unit
    /// Weekdays 1 (Monday) … 7 (Sunday) for weekly rules, days of the month for monthly ones.
    public var on: [Int]
    public var from: Anchor
    public var until: DateValue?

    public init(count: Int = 1, unit: Unit, on: [Int] = [], from: Anchor = .due, until: DateValue? = nil) {
        self.count = max(1, count)
        self.unit = unit
        self.on = on
        self.from = from
        self.until = until
    }

    public static let weekdayNames = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]

    /// Parses `every` (`1w`, `2d`, `1m`, `1y`).
    public static func parseEvery(_ text: String) -> (Int, Unit)? {
        let trimmed = text.trimmingCharacters(in: .whitespaces).lowercased()
        guard let unitCharacter = trimmed.last, let unit = Unit(rawValue: String(unitCharacter)),
            let count = Int(trimmed.dropLast()), count > 0
        else { return nil }
        return (count, unit)
    }

    public var everyText: String { "\(count)\(unit.rawValue)" }

    /// The first occurrence strictly after `reference` (a day, at the reference's time of day).
    public func next(after reference: Date, calendar: Calendar = .current) -> Date? {
        let component: Calendar.Component =
            [.day: .day, .week: .weekOfYear, .month: .month, .year: .year][unit] ?? .day
        if unit == .week, !on.isEmpty {
            // The next listed weekday; past the last one, jump `count` weeks from this week's start.
            let weekday = isoWeekday(reference, calendar)
            if let later = on.sorted().first(where: { $0 > weekday }) {
                return calendar.date(byAdding: .day, value: later - weekday, to: reference)
            }
            let first = on.min() ?? weekday
            let daysToMonday = -(weekday - 1)
            guard let monday = calendar.date(byAdding: .day, value: daysToMonday, to: reference),
                let nextWeek = calendar.date(byAdding: .weekOfYear, value: count, to: monday)
            else { return nil }
            return calendar.date(byAdding: .day, value: first - 1, to: nextWeek)
        }
        if unit == .month, !on.isEmpty {
            let day = calendar.component(.day, from: reference)
            if let later = on.sorted().first(where: { $0 > day }),
                let date = setting(day: later, in: reference, calendar)
            {
                return date
            }
            guard let nextMonth = calendar.date(byAdding: .month, value: count, to: reference) else { return nil }
            return setting(day: on.min() ?? day, in: nextMonth, calendar)
        }
        return calendar.date(byAdding: component, value: count, to: reference)
    }

    private func isoWeekday(_ date: Date, _ calendar: Calendar) -> Int {
        let weekday = calendar.component(.weekday, from: date)  // 1 = Sunday
        return weekday == 1 ? 7 : weekday - 1
    }

    private func setting(day: Int, in date: Date, _ calendar: Calendar) -> Date? {
        var parts = calendar.dateComponents([.year, .month, .hour, .minute, .second], from: date)
        let range = calendar.range(of: .day, in: .month, for: date) ?? 1..<29
        parts.day = min(day, range.upperBound - 1)
        return calendar.date(from: parts)
    }
}

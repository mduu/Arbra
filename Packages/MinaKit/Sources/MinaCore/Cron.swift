import Foundation

/// A cron expression in local time: `minute hour day-of-month month day-of-week`, with `*`, lists (`1,15`), ranges
/// (`8-17`), steps (`*/15`, `8-14/2`) and weekday names (`mon`…`sun`; `0` and `7` are Sunday). As in cron, when both
/// day fields are restricted a day matching either runs.
public struct CronExpression: Hashable, Sendable, CustomStringConvertible {
    public let minutes: Set<Int>
    public let hours: Set<Int>
    public let daysOfMonth: Set<Int>
    public let months: Set<Int>
    /// Weekdays as in `Calendar` (1 Sunday … 7 Saturday).
    public let weekdays: Set<Int>
    let dayOfMonthIsAny: Bool
    let weekdayIsAny: Bool
    /// The expression as written (normalised whitespace).
    public let description: String

    public enum ParseError: Error, Equatable, CustomStringConvertible {
        case fieldCount(Int)
        case invalid(field: String, value: String)

        public var description: String {
            switch self {
            case .fieldCount(let count): "A cron expression has 5 fields (minute hour day month weekday), not \(count)."
            case .invalid(let field, let value): "“\(value)” is not a valid \(field)."
            }
        }
    }

    public init(_ text: String) throws {
        let fields = text.split(whereSeparator: \.isWhitespace).map { String($0).lowercased() }
        guard fields.count == 5 else { throw ParseError.fieldCount(fields.count) }
        minutes = try Self.values(fields[0], in: 0...59, name: "minute")
        hours = try Self.values(fields[1], in: 0...23, name: "hour")
        daysOfMonth = try Self.values(fields[2], in: 1...31, name: "day of month")
        months = try Self.values(fields[3], in: 1...12, name: "month", names: Self.monthNames)
        let cronWeekdays = try Self.values(fields[4], in: 0...7, name: "weekday", names: Self.weekdayNames)
        weekdays = Set(cronWeekdays.map { $0 % 7 + 1 })
        dayOfMonthIsAny = fields[2] == "*"
        weekdayIsAny = fields[4] == "*"
        description = fields.joined(separator: " ")
    }

    /// Whether the expression runs at the minute of `date`.
    public func matches(_ date: Date, calendar: Calendar = .current) -> Bool {
        let parts = calendar.dateComponents([.minute, .hour, .day, .month, .weekday], from: date)
        guard let minute = parts.minute, let hour = parts.hour else { return false }
        return minutes.contains(minute) && hours.contains(hour) && runs(onDayOf: date, calendar: calendar)
    }

    /// Whether the expression runs on the day of `date` (at some time).
    public func runs(onDayOf date: Date, calendar: Calendar = .current) -> Bool {
        let parts = calendar.dateComponents([.day, .month, .weekday], from: date)
        guard let day = parts.day, let month = parts.month, let weekday = parts.weekday, months.contains(month) else {
            return false
        }
        let dayMatches = daysOfMonth.contains(day)
        let weekdayMatches = weekdays.contains(weekday)
        if dayOfMonthIsAny || weekdayIsAny { return dayMatches && weekdayMatches }
        return dayMatches || weekdayMatches
    }

    /// The first run strictly after `date` (within about five years), at second zero.
    public func next(after date: Date, calendar: Calendar = .current) -> Date? {
        var day = calendar.startOfDay(for: date)
        for _ in 0..<(366 * 5) {
            if runs(onDayOf: day, calendar: calendar) {
                for time in times(on: day, calendar: calendar) where time > date { return time }
            }
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else { return nil }
            day = nextDay
        }
        return nil
    }

    /// The latest run at or before `date` (within about five years).
    public func previous(before date: Date, calendar: Calendar = .current) -> Date? {
        var day = calendar.startOfDay(for: date)
        for _ in 0..<(366 * 5) {
            if runs(onDayOf: day, calendar: calendar) {
                for time in times(on: day, calendar: calendar).reversed() where time <= date { return time }
            }
            guard let previousDay = calendar.date(byAdding: .day, value: -1, to: day) else { return nil }
            day = previousDay
        }
        return nil
    }

    private func times(on day: Date, calendar: Calendar) -> [Date] {
        hours.sorted().flatMap { hour in
            minutes.sorted().compactMap { minute in
                calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
            }
        }
    }

    static let weekdayNames = ["sun": 0, "mon": 1, "tue": 2, "wed": 3, "thu": 4, "fri": 5, "sat": 6]
    static let monthNames = [
        "jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6, "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11,
        "dec": 12,
    ]

    private static func values(_ field: String, in range: ClosedRange<Int>, name: String, names: [String: Int] = [:])
        throws
        -> Set<Int>
    {
        var result = Set<Int>()
        for part in field.split(separator: ",").map(String.init) {
            let pieces = part.split(separator: "/", maxSplits: 1).map(String.init)
            let step = pieces.count == 2 ? Int(pieces[1]) : 1
            guard let step, step > 0 else { throw ParseError.invalid(field: name, value: part) }
            let span: ClosedRange<Int>
            if pieces[0] == "*" {
                span = range
            } else {
                let bounds = pieces[0].split(separator: "-", maxSplits: 1).map { value in
                    Int(value) ?? names[String(value)]
                }
                guard let lower = bounds.first.flatMap({ $0 }), range.contains(lower) else {
                    throw ParseError.invalid(field: name, value: part)
                }
                let upper = bounds.count == 2 ? bounds[1] : (pieces.count == 2 ? range.upperBound : lower)
                guard let upper, range.contains(upper), lower <= upper else {
                    throw ParseError.invalid(field: name, value: part)
                }
                span = lower...upper
            }
            result.formUnion(stride(from: span.lowerBound, through: span.upperBound, by: step))
        }
        guard !result.isEmpty else { throw ParseError.invalid(field: name, value: field) }
        return result
    }
}

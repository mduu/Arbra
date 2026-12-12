import Foundation

/// A date as written in the files: a calendar day (`2026-12-18`) or a moment with time (`2026-12-18T14:00:00+01:00`).
public enum DateValue: Hashable, Sendable {
    /// A whole day without time, independent of the time zone.
    case day(year: Int, month: Int, day: Int)
    /// A moment in time.
    case moment(Date)

    /// Parses the text form used in the frontmatter. Returns nil for anything else.
    public init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if trimmed.count == 10, let day = Self.parseDay(trimmed) {
            self = day
        } else if let date = Self.momentFormatter.date(from: trimmed)
            ?? Self.momentFormatterFractional.date(from: trimmed)
        {
            self = .moment(date)
        } else {
            return nil
        }
    }

    /// The text form for the frontmatter; moments use the offset of `timeZone`.
    public func text(in timeZone: TimeZone = .current) -> String {
        switch self {
        case .day(let year, let month, let day):
            return String(format: "%04d-%02d-%02d", year, month, day)
        case .moment(let date):
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime]
            formatter.timeZone = timeZone
            return formatter.string(from: date)
        }
    }

    /// Whether the value carries a time of day.
    public var hasTime: Bool {
        if case .moment = self { return true }
        return false
    }

    /// The day this value falls on in `calendar`.
    public func dayComponents(in calendar: Calendar = .current) -> DateComponents {
        switch self {
        case .day(let year, let month, let day):
            return DateComponents(year: year, month: month, day: day)
        case .moment(let date):
            return calendar.dateComponents([.year, .month, .day], from: date)
        }
    }

    /// The start of the day, or the moment itself, in `calendar`.
    public func date(in calendar: Calendar = .current) -> Date {
        switch self {
        case .day(let year, let month, let day):
            return calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
        case .moment(let date):
            return date
        }
    }

    /// The whole day containing `date` in `calendar`.
    public static func day(of date: Date, in calendar: Calendar = .current) -> DateValue {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return .day(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    private static func parseDay(_ text: String) -> DateValue? {
        let parts = text.split(separator: "-")
        guard parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
            (1...12).contains(month), (1...31).contains(day)
        else { return nil }
        return .day(year: year, month: month, day: day)
    }

    nonisolated(unsafe) private static let momentFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    nonisolated(unsafe) private static let momentFormatterFractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
}

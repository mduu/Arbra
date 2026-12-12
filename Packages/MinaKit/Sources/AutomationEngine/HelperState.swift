import Foundation
import MinaCore

/// What the helper remembers between passes (`Application Support/Mina/helper-state.json`): automations it found
/// not runnable here, per scheduled time. Without it, an automation of another Mac stays due for the whole catch-up
/// window, and every pass would load the whole container again to find that out.
public struct HelperState: Codable, Equatable, Sendable {
    /// Automation id → the scheduled time it was skipped for.
    public var skipped: [String: Date] = [:]

    public init(skipped: [String: Date] = [:]) {
        self.skipped = skipped
    }

    public static var file: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appending(
            path: "Mina/helper-state.json")
    }

    public static func load(from file: URL = file) -> HelperState {
        guard let data = try? Data(contentsOf: file) else { return HelperState() }
        return (try? JSONDecoder().decode(HelperState.self, from: data)) ?? HelperState()
    }

    public func save(to file: URL = file) {
        guard Self.load(from: file) != self, let data = try? JSONEncoder().encode(self) else { return }
        try? FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }

    /// The due automations not already found unrunnable for their current scheduled time.
    public func unchecked(_ due: [Automation], now: Date, calendar: Calendar = .current) -> [Automation] {
        due.filter { automation in
            guard let scheduled = automation.schedule.previous(before: now, calendar: calendar) else { return true }
            return skipped[automation.id.rawValue] != scheduled
        }
    }

    /// Remembers the due automations that may not run here, for their current scheduled time.
    public mutating func remember(notRunnable: [Automation], now: Date, calendar: Calendar = .current) {
        for automation in notRunnable {
            skipped[automation.id.rawValue] = automation.schedule.previous(before: now, calendar: calendar)
        }
    }
}

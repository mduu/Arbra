import Foundation
import MinaCore

/// What the helper remembers between passes (`Application Support/Mina/helper-state.json`): automations it found
/// not runnable here, per scheduled time. Without it, an automation of another Mac stays due for the whole catch-up
/// window, and every pass would load the whole container again to find that out.
public struct HelperState: Codable, Equatable, Sendable {
    /// One automation found not runnable: for which scheduled time, and the container as it was then.
    public struct Skip: Codable, Equatable, Sendable {
        public var scheduled: Date
        public var fingerprint: Double
    }

    /// Automation id → why it is skipped.
    public var skipped: [String: Skip] = [:]

    public init(skipped: [String: Skip] = [:]) {
        self.skipped = skipped
    }

    public static var file: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appending(path: "Mina/helper-state.json")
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

    /// The due automations not already found unrunnable for their current scheduled time, unless the container
    /// changed since (a corrected context should let the automation run without waiting for its next time).
    public func unchecked(_ due: [Automation], now: Date, fingerprint: Double, calendar: Calendar = .current)
        -> [Automation]
    {
        due.filter { automation in
            guard let scheduled = automation.schedule.previous(before: now, calendar: calendar),
                let skip = skipped[automation.id.rawValue]
            else { return true }
            return skip.scheduled != scheduled || skip.fingerprint != fingerprint
        }
    }

    /// Remembers the due automations that may not run here, for their current scheduled time, and forgets skips of
    /// earlier times.
    public mutating func remember(
        notRunnable: [Automation], now: Date, fingerprint: Double, calendar: Calendar = .current
    ) {
        skipped = skipped.filter { now.timeIntervalSince($0.value.scheduled) < AutomationPlanner.catchUpWindow }
        for automation in notRunnable {
            guard let scheduled = automation.schedule.previous(before: now, calendar: calendar) else { continue }
            skipped[automation.id.rawValue] = Skip(scheduled: scheduled, fingerprint: fingerprint)
        }
    }

    /// A cheap sign that the container changed: the latest modification date of its folders (files are written
    /// atomically, so their folder changes too) and of `mina.md`. Only metadata is read, no file content.
    public static func fingerprint(of root: URL) -> Double {
        let manager = FileManager.default
        var paths = ["mina.md", "contexts", "groups", "inbox", "lists"].map { root.appending(path: $0) }
        let lists = root.appending(path: "lists", directoryHint: .isDirectory)
        paths += (try? manager.contentsOfDirectory(at: lists, includingPropertiesForKeys: nil)) ?? []
        return paths.compactMap { url in
            (try? manager.attributesOfItem(atPath: url.path)[.modificationDate] as? Date)?.timeIntervalSince1970
        }.max() ?? 0
    }
}

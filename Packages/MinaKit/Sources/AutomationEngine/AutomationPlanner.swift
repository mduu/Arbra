import Foundation
import MinaCore

/// Decides which automations are due (pure, so the app and the helper agree and tests can pin the clock).
public enum AutomationPlanner {
    /// A run missed by more than this (Mac off over the weekend) is skipped, not caught up.
    public static let catchUpWindow: TimeInterval = 6 * 3600

    /// Automations whose latest scheduled time has passed without a run since, within the catch-up window,
    /// and that are not running right now.
    public static func due(_ automations: [Automation], runs: [AutomationRun], now: Date, calendar: Calendar = .current)
        -> [Automation]
    {
        automations.filter { automation in
            guard automation.enabled, let scheduled = automation.schedule.previous(before: now, calendar: calendar),
                now.timeIntervalSince(scheduled) < catchUpWindow
            else { return false }
            let own = runs.filter { $0.automation == automation.id }
            if own.contains(where: { $0.state == .running }) { return false }
            let last = own.map(\.started).max() ?? .distantPast
            return last < scheduled
        }
    }

    /// The next time any enabled automation is due, for the app's single timer.
    public static func nextDue(_ automations: [Automation], after now: Date, calendar: Calendar = .current) -> Date? {
        automations.filter(\.enabled).compactMap { $0.schedule.next(after: now, calendar: calendar) }.min()
    }

    /// Runs left in *running* although their process is gone (the Mac slept through a crash or a restart).
    public static func stale(_ runs: [AutomationRun], host: String, isAlive: (Int32) -> Bool) -> [AutomationRun] {
        runs.filter { run in
            guard run.host == host, run.state == .running else { return false }
            guard let pid = run.pid else { return Date().timeIntervalSince(run.started) > 3600 }
            return !isAlive(pid)
        }
    }
}

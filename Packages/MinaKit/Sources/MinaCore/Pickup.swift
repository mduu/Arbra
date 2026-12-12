import Foundation

/// Which tasks this Mac picks up by itself (`specs/projectidea.md` §5.6, product rule 4): only tasks marked to run
/// whose effective context names this host and allows running, that no host has claimed yet. No race between Macs:
/// a task belongs to exactly one host through its context.
public enum PickupRules {
    /// Whether `hostID` may start `task` on its own.
    /// - Parameters:
    ///   - host: the host the task's contexts resolve to (`ContextResolver.host`), nil on conflict or none.
    ///   - runAllowed: whether a context of the task that names this host allows running.
    ///   - claimed: whether any host already wrote a status for the task.
    public static func shouldPickUp(task: TaskItem, hostID: String, host: String?, runAllowed: Bool, claimed: Bool)
        -> Bool
    {
        task.run && !task.isDone && host == hostID && runAllowed && !claimed
    }

    /// A pickup that failed (no worktree, no Claude) is tried again only after the task changed, not on every
    /// reload (each reload would repeat the git calls and the error).
    public static func mayRetry(_ task: TaskItem, failedAs failed: TaskItem?) -> Bool {
        failed != task
    }
}

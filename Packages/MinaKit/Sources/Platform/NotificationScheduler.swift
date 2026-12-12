import Foundation
import MinaCore
import OSLog
import Synchronization
import UserNotifications

/// What the user chose on a task notification.
public enum NotificationAction: Sendable, Equatable {
    case done
    case snooze
    case open
}

/// Schedules Mina's local notifications (`specs/architecture.md` §15).
public protocol NotificationScheduling: Sendable {
    func requestAuthorization() async -> Bool
    /// Makes the pending notifications match `notifications`: idempotent by identifier.
    func replaceAll(with notifications: [PlannedNotification]) async
    /// Removes every pending notification Mina planned.
    func removeAll() async
    /// Withdraws the delivered notifications of a task.
    func removeDelivered(for taskID: ItemID) async
    /// Receives the action the user picks on a notification, on the main actor; actions that came before (the app
    /// launched from a notification) are handed over when it is set.
    func setActionHandler(_ handler: @escaping @MainActor @Sendable (NotificationAction, ItemID?) -> Void)
}

/// What decides whether a pending request is still up to date.
public struct NotificationFingerprint: Hashable, Sendable {
    public var dateComponents: DateComponents
    public var title: String
    public var body: String
    public var taskID: String?

    public init(dateComponents: DateComponents, title: String, body: String, taskID: String?) {
        self.dateComponents = dateComponents
        self.title = title
        self.body = body
        self.taskID = taskID
    }
}

/// The plan for bringing the pending requests in line with the planned notifications.
public struct NotificationChanges: Equatable, Sendable {
    public var remove: [String]
    public var add: [PlannedNotification]
}

/// Schedules through `UNUserNotificationCenter` and reports the user's actions.
///
/// Create one per process, in the app (it needs a bundle); it sets itself as the center's delegate.
public final class UserNotificationScheduler: NSObject, NotificationScheduling, UNUserNotificationCenterDelegate,
    @unchecked Sendable
{
    /// Identifiers of planned notifications start with one of these (see `NotificationPlanner`).
    public static let identifierPrefixes = ["reminder-", "start-", "due-", "meeting-"]
    static let categoryID = "task"
    static let doneActionID = "done"
    static let snoozeActionID = "snooze"
    static let taskIDKey = "taskID"
    static let components: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]

    private let center: UNUserNotificationCenter
    private let calendar: Calendar
    private let handler = Mutex<(@MainActor @Sendable (NotificationAction, ItemID?) -> Void)?>(nil)
    /// Responses that arrived before `onAction` was set (the app launched from a notification); handed over once it is.
    private let early = Mutex<[(NotificationAction, ItemID?)]>([])
    private let logger = Logger(subsystem: "com.marcduerst.mina", category: "notifications")

    /// Called on the main actor when the user picks an action or opens a notification.
    public var onAction: (@MainActor @Sendable (_ action: NotificationAction, _ taskID: ItemID?) -> Void)? {
        get { handler.withLock { $0 } }
        set {
            handler.withLock { $0 = newValue }
            guard let newValue else { return }
            let waiting = early.withLock { pending in
                defer { pending = [] }
                return pending
            }
            guard !waiting.isEmpty else { return }
            Task { @MainActor in waiting.forEach { newValue($0.0, $0.1) } }
        }
    }

    public func setActionHandler(_ handler: @escaping @MainActor @Sendable (NotificationAction, ItemID?) -> Void) {
        onAction = handler
    }

    public init(center: UNUserNotificationCenter = .current(), calendar: Calendar = .current) {
        self.center = center
        self.calendar = calendar
        super.init()
        center.delegate = self
        let done = UNNotificationAction(identifier: Self.doneActionID, title: String(localized: "Done"), options: [])
        let snooze = UNNotificationAction(
            identifier: Self.snoozeActionID, title: String(localized: "Snooze 1 hour"), options: [])
        center.setNotificationCategories([
            UNNotificationCategory(
                identifier: Self.categoryID, actions: [done, snooze], intentIdentifiers: [], options: [])
        ])
    }

    public func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            logger.error("Notification authorization failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    public func replaceAll(with notifications: [PlannedNotification]) async {
        var pending: [String: NotificationFingerprint] = [:]
        for request in await center.pendingNotificationRequests() {
            guard let trigger = request.trigger as? UNCalendarNotificationTrigger else { continue }
            pending[request.identifier] = NotificationFingerprint(
                dateComponents: trigger.dateComponents, title: request.content.title, body: request.content.body,
                taskID: request.content.userInfo[Self.taskIDKey] as? String)
        }
        let changes = Self.changes(pending: pending, planned: notifications, calendar: calendar)
        if !changes.remove.isEmpty { center.removePendingNotificationRequests(withIdentifiers: changes.remove) }
        for notification in changes.add {
            do {
                try await center.add(request(for: notification))
            } catch {
                logger.error("Scheduling a notification failed: \(error.localizedDescription, privacy: .public)")
            }
        }
        logger.debug("Notifications: \(changes.remove.count) removed, \(changes.add.count) scheduled")
    }

    public func removeAll() async {
        let ids = await center.pendingNotificationRequests().map(\.identifier).filter(Self.isPlanned)
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    public func removeDelivered(for taskID: ItemID) async {
        let ids = await center.deliveredNotifications()
            .filter { $0.request.content.userInfo[Self.taskIDKey] as? String == taskID.rawValue }
            .map(\.request.identifier)
        if !ids.isEmpty { center.removeDeliveredNotifications(withIdentifiers: ids) }
    }

    /// Which pending requests to remove and which planned ones to add (adding replaces one with the same identifier).
    /// Pending requests that are not Mina's planned ones are left alone.
    public static func changes(
        pending: [String: NotificationFingerprint], planned: [PlannedNotification], calendar: Calendar
    ) -> NotificationChanges {
        let plannedIDs = Set(planned.map(\.id))
        let remove = pending.keys.filter { isPlanned($0) && !plannedIDs.contains($0) }.sorted()
        var seen: Set<String> = []
        let add = planned.filter { notification in
            guard seen.insert(notification.id).inserted else { return false }
            return pending[notification.id] != fingerprint(of: notification, calendar: calendar)
        }
        return NotificationChanges(remove: remove, add: add)
    }

    static func isPlanned(_ identifier: String) -> Bool {
        identifierPrefixes.contains { identifier.hasPrefix($0) }
    }

    static func fingerprint(of notification: PlannedNotification, calendar: Calendar) -> NotificationFingerprint {
        NotificationFingerprint(
            dateComponents: calendar.dateComponents(components, from: notification.fireDate), title: notification.title,
            body: notification.body, taskID: notification.taskID?.rawValue)
    }

    private func request(for notification: PlannedNotification) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = notification.title
        content.body = notification.body
        content.sound = .default
        content.threadIdentifier = notification.taskID?.rawValue ?? notification.kind.rawValue
        if let taskID = notification.taskID {
            content.categoryIdentifier = Self.categoryID
            content.userInfo = [Self.taskIDKey: taskID.rawValue]
        }
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: Self.fingerprint(of: notification, calendar: calendar).dateComponents, repeats: false)
        return UNNotificationRequest(identifier: notification.id, content: content, trigger: trigger)
    }

    static func action(for identifier: String) -> NotificationAction? {
        switch identifier {
        case doneActionID: .done
        case snoozeActionID: .snooze
        case UNNotificationDefaultActionIdentifier: .open
        default: nil
        }
    }

    // MARK: UNUserNotificationCenterDelegate

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    public func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse)
        async
    {
        guard let action = Self.action(for: response.actionIdentifier) else { return }
        let taskID = (response.notification.request.content.userInfo[Self.taskIDKey] as? String).flatMap(ItemID.init)
        guard let handler = onAction else {
            early.withLock { $0.append((action, taskID)) }
            return
        }
        await MainActor.run { handler(action, taskID) }
    }
}

/// Records the calls, for tests and previews.
public final class FakeNotificationScheduler: NotificationScheduling {
    public struct Calls: Sendable, Equatable {
        public var authorizationRequests = 0
        public var replaced: [[PlannedNotification]] = []
        public var removeAllCount = 0
        public var removedDelivered: [ItemID] = []
        /// What is pending now: the last `replaceAll`, empty after `removeAll`.
        public var scheduled: [PlannedNotification] = []
    }

    private let state: Mutex<Calls>
    private let authorized: Bool

    public func setActionHandler(_ handler: @escaping @MainActor @Sendable (NotificationAction, ItemID?) -> Void) {}

    public init(authorized: Bool = true) {
        self.authorized = authorized
        state = Mutex(Calls())
    }

    public var calls: Calls { state.withLock { $0 } }

    public func requestAuthorization() async -> Bool {
        state.withLock { $0.authorizationRequests += 1 }
        return authorized
    }

    public func replaceAll(with notifications: [PlannedNotification]) async {
        state.withLock {
            $0.replaced.append(notifications)
            $0.scheduled = notifications
        }
    }

    public func removeAll() async {
        state.withLock {
            $0.removeAllCount += 1
            $0.scheduled = []
        }
    }

    public func removeDelivered(for taskID: ItemID) async {
        state.withLock { $0.removedDelivered.append(taskID) }
    }
}

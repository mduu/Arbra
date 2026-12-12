import Foundation
import MinaCore
import MinaStore
import Platform

/// Reminders on the iPhone, planned locally like Apple Reminders: the same planner as the Mac (reminders, start,
/// due heads-up, meetings with notes; the nearest ones), with Done and Snooze. Re-planned whenever the container is
/// read; iCloud cannot wake the app, so a change made on the Mac arrives with the next launch or visit.
extension MobileModel {
    static let notificationsKey = "notifications.onThisDevice"

    /// Asks for permission when on, routes the notification actions, and plans.
    func startNotifications() async {
        (scheduler as? UserNotificationScheduler)?.onAction = { [weak self] action, taskID in
            self?.handleNotification(action, taskID: taskID)
        }
        if notificationsOn { _ = await scheduler.requestAuthorization() }
        rescheduleNotifications()
    }

    /// Plans the notifications again (after the next change has settled, so a burst of writes plans once).
    func rescheduleNotifications() {
        notificationPlanning?.cancel()
        let scheduler = scheduler
        guard notificationsOn else {
            notificationPlanning = Task { await scheduler.removeAll() }
            return
        }
        let meetings = events.compactMap { event in snapshot.meetingNote(for: event).map { (event, $0.id) } }
        let planned = NotificationPlanner.plan(tasks: snapshot.allTasks, meetingsWithNotes: meetings)
        notificationPlanning = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await scheduler.replaceAll(with: planned)
        }
    }

    func setNotifications(on: Bool) {
        notificationsOn = on
        UserDefaults.standard.set(on, forKey: Self.notificationsKey)
        Task {
            if on { _ = await scheduler.requestAuthorization() }
            rescheduleNotifications()
        }
    }

    private func handleNotification(_ action: NotificationAction, taskID: ItemID?) {
        guard let taskID, let task = snapshot.task(taskID) else { return }
        switch action {
        case .done:
            // Done, not a toggle: the task may already be done on another device.
            if !task.isDone { perform { try await $0.setDone(taskID, true) } }
        case .snooze:
            var snoozed = task
            snoozed.reminders.append(.at(.moment(Date().addingTimeInterval(3600))))
            update(snoozed)
        case .open:
            routeRequest = .task(taskID)
        }
    }
}

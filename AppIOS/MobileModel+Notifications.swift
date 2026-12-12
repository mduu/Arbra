import Foundation
import MinaCore
import MinaStore
import Platform

/// Reminders planned on the iPhone itself, with the Mac's planner; iCloud cannot wake the app, so a change made on the
/// Mac arrives with the next launch or visit.
extension MobileModel {
    static let notificationsKey = "notifications.onThisDevice"

    /// Routes the notification actions; called once the container is loaded, so an action that launched the app
    /// (held by the scheduler until now) finds its task.
    func routeNotificationActions() {
        scheduler.setActionHandler { [weak self] action, taskID in
            self?.handleNotification(action, taskID: taskID)
        }
    }

    /// Asks for permission when on, and plans.
    func startNotifications() async {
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
            // Refused in iOS: the switch goes back off rather than promise reminders that never come.
            if on, !(await scheduler.requestAuthorization()) {
                notificationsOn = false
                UserDefaults.standard.set(false, forKey: Self.notificationsKey)
            }
            rescheduleNotifications()
        }
    }

    private func handleNotification(_ action: NotificationAction, taskID: ItemID?) {
        guard let taskID else { return }
        if action == .open {
            routeRequest = .task(taskID)
            return
        }
        // The app may have slept for days: read the container first, so Done or Snooze builds on the task as it is
        // now and does not write back an old copy over changes made on the Mac.
        Task {
            await reload()
            guard let task = snapshot.task(taskID) else { return }
            if action == .done {
                // Done, not a toggle: the task may already be done on another device.
                if !task.isDone { perform { try await $0.setDone(taskID, true) } }
                await scheduler.removeDelivered(for: taskID)
            } else {
                var snoozed = task
                snoozed.reminders.append(.at(.moment(Date().addingTimeInterval(3600))))
                update(snoozed)
            }
        }
    }
}

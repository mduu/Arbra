import FeatureLists
import Foundation
import MinaCore
import Platform

/// Calendar, notifications and meeting notes (specs/architecture.md §15).
extension AppModel {
    // MARK: Calendar

    /// Settings of this device: which calendars are mine, and their group.
    static let myCalendarsKey = "myCalendars"
    static let calendarGroupsKey = "calendarGroups"

    func startPlanning() async {
        calendarAccess = await calendarSource.authorizationStatus()
        if calendarAccess == .granted { await refreshCalendar() }
        calendarTask = Task { [weak self] in
            guard let self else { return }
            for await _ in calendarSource.changes() { await self.refreshCalendar() }
        }
        (scheduler as? UserNotificationScheduler)?.onAction = { [weak self] action, taskID in
            self?.handleNotification(action, taskID: taskID)
        }
        _ = await scheduler.requestAuthorization()
        rescheduleNotifications()
    }

    func requestCalendarAccess() async {
        calendarAccess = await calendarSource.requestAccess()
        await refreshCalendar()
    }

    func refreshCalendar() async {
        calendars = await calendarSource.calendars()
        if myCalendarIDs.isEmpty, !calendars.isEmpty, !UserDefaults.standard.bool(forKey: "myCalendarsChosen") {
            // First run: every calendar that is not a subscription counts as mine until the user picks.
            myCalendarIDs = Set(calendars.filter { !$0.isSubscribed }.map(\.id))
        }
        let start = Calendar.current.startOfDay(for: Date())
        let end = Calendar.current.date(byAdding: .day, value: 21, to: start) ?? start
        events = await calendarSource.events(from: start, to: end, calendarIDs: myCalendarIDs)
            .sorted { $0.start < $1.start }
        rescheduleNotifications()
    }

    var myCalendarIDs: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: Self.myCalendarsKey) ?? []) }
        set {
            UserDefaults.standard.set(Array(newValue), forKey: Self.myCalendarsKey)
            UserDefaults.standard.set(true, forKey: "myCalendarsChosen")
        }
    }

    var calendarGroups: [String: ItemID] {
        get {
            let raw = UserDefaults.standard.dictionary(forKey: Self.calendarGroupsKey) as? [String: String] ?? [:]
            return raw.compactMapValues(ItemID.init)
        }
        set { UserDefaults.standard.set(newValue.mapValues(\.rawValue), forKey: Self.calendarGroupsKey) }
    }

    func setCalendar(_ id: String, mine: Bool) {
        var ids = myCalendarIDs
        if mine { ids.insert(id) } else { ids.remove(id) }
        myCalendarIDs = ids
        Task { await refreshCalendar() }
    }

    func setCalendar(_ id: String, group: ItemID?) {
        var groups = calendarGroups
        groups[id] = group
        calendarGroups = groups
    }

    /// Today's meetings of my calendars.
    var todayEvents: [CalendarEvent] {
        events.filter { Calendar.current.isDateInToday($0.start) }
    }

    /// Free minutes between today's meetings, nil without calendar access.
    var freeMinutesToday: Int? {
        calendarAccess == .granted ? DayCapacity().freeMinutes(on: Date(), events: todayEvents, now: Date()) : nil
    }

    /// The current meeting, or else the next one today.
    var currentOrNextMeeting: CalendarEvent? {
        let now = Date()
        return todayEvents.first { $0.isBusy && $0.end > now }
    }

    // MARK: Meeting notes

    /// The note linked to this occurrence: its own note, or the open note of its series.
    func meetingNote(for event: CalendarEvent) -> TaskItem? {
        let notes = snapshot.allTasks.filter { $0.meeting != nil }
        return notes.first { $0.meeting?.matches(event) == true }
            ?? notes.first { !$0.isDone && $0.meeting?.series == true && $0.meeting?.event == event.externalID }
    }

    var notedEventIDs: Set<String> {
        Set(todayEvents.filter { meetingNote(for: $0) != nil }.map(\.id))
    }

    /// Opens the note of a meeting in the floating window, creating it first if there is none.
    func openMeetingNote(for event: CalendarEvent) {
        if let note = meetingNote(for: event) {
            meetingNoteWindow.show(noteID: note.id, model: self)
            return
        }
        let target = meetingList(for: event)
        let recurring = events.filter { $0.externalID == event.externalID }.count > 1
        perform { store in
            let note = try await store.addMeetingNote(for: event, series: recurring, in: target)
            await MainActor.run { self.meetingNoteWindow.show(noteID: note.id, model: self) }
        }
    }

    /// A list called "Meetings" in the calendar's group, else the Inbox.
    private func meetingList(for event: CalendarEvent) -> ListRef {
        let group = calendarGroups[event.calendarID]
        let candidates = snapshot.lists.filter { $0.title.localizedCaseInsensitiveContains("meeting") }
        if let list = candidates.first(where: { $0.group == group }) ?? candidates.first { return .list(list.id) }
        return .inbox
    }

    /// Ticks off a meeting note; a series note moves to the next occurrence.
    func finishMeetingNote(_ note: TaskItem) {
        guard let link = note.meeting else { return toggle(note) }
        let next = events.first { $0.externalID == link.event && $0.start > link.at.addingTimeInterval(60) }?.start
        perform { try await $0.completeMeetingNote(note.id, nextOccurrence: next) }
    }

    // MARK: Notifications

    func rescheduleNotifications() {
        let meetings = todayEvents.compactMap { event in meetingNote(for: event).map { (event, $0.id) } }
        let planned = NotificationPlanner.plan(tasks: snapshot.allTasks, meetingsWithNotes: meetings)
        let scheduler = scheduler
        Task { await scheduler.replaceAll(with: planned) }
    }

    private func handleNotification(_ action: NotificationAction, taskID: ItemID?) {
        guard let taskID, let task = snapshot.task(taskID) else { return }
        switch action {
        case .done:
            toggle(task)
        case .snooze:
            var snoozed = task
            snoozed.reminders.append(.at(.moment(Date().addingTimeInterval(3600))))
            update(snoozed)
        case .open:
            if task.meeting != nil {
                meetingNoteWindow.show(noteID: task.id, model: self)
            } else {
                reveal(task.id)
            }
        }
    }
}

extension FakeCalendarSource {
    /// A demo day of meetings (`--demo-calendar`, screenshots and checks without calendar access).
    static func demo(now: Date = Date()) -> FakeCalendarSource {
        let calendar = Calendar.current
        func at(_ hour: Int, _ minute: Int = 0, dayOffset: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: dayOffset, to: now) ?? now
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? now
        }
        let work = CalendarInfo(id: "demo-work", title: "Work", source: "Exchange", colorHex: "#E07A4F")
        let home = CalendarInfo(id: "demo-home", title: "Home", source: "iCloud", colorHex: "#4F8BE0")
        let events = [
            CalendarEvent(
                externalID: "standup", title: "Team stand-up", start: at(9, 15), end: at(9, 30), calendarID: work.id),
            CalendarEvent(externalID: "weekly", title: "Weekly sync", start: at(10), end: at(11), calendarID: work.id),
            CalendarEvent(
                externalID: "weekly", title: "Weekly sync", start: at(10, dayOffset: 7), end: at(11, dayOffset: 7),
                calendarID: work.id),
            CalendarEvent(
                externalID: "review", title: "Architecture review", start: at(14), end: at(15, 30), calendarID: work.id),
            CalendarEvent(externalID: "dentist", title: "Dentist", start: at(17, 30), end: at(18), calendarID: home.id),
        ]
        return FakeCalendarSource(calendars: [work, home], events: events, access: .granted, accessOnRequest: .granted)
    }
}

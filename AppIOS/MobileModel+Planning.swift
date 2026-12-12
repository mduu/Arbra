import Foundation
import MinaCore
import MinaStore
import Platform

/// Today on iOS: the meetings of this device's calendars, their notes and the AI briefing.
extension MobileModel {
    /// The calendars that count as mine; until the user picks, every one that is not a subscription.
    private static let myCalendarsKey = "myCalendars"

    func refreshCalendar() async {
        calendarAccess = await calendarSource.authorizationStatus()
        guard calendarAccess == .granted else { return }
        calendars = await calendarSource.calendars()
        var mine = Set(UserDefaults.standard.stringArray(forKey: Self.myCalendarsKey) ?? [])
        if mine.isEmpty { mine = Set(calendars.filter { !$0.isSubscribed }.map(\.id)) }
        let start = Calendar.current.startOfDay(for: Date())
        let end = Calendar.current.date(byAdding: .day, value: 14, to: start) ?? start
        events = await calendarSource.events(from: start, to: end, calendarIDs: mine).sorted { $0.start < $1.start }
    }

    func requestCalendarAccess() async {
        calendarAccess = await calendarSource.requestAccess()
        await refreshCalendar()
    }

    var todayEvents: [CalendarEvent] { events.filter { Calendar.current.isDateInToday($0.start) } }

    /// Free minutes between today's meetings, nil without calendar access.
    var freeMinutesToday: Int? {
        calendarAccess == .granted ? DayCapacity().freeMinutes(on: Date(), events: todayEvents, now: Date()) : nil
    }

    var plannedToday: Effort {
        let rules = PlanningRules()
        return rules.plannedEffort(snapshot.allTasks.filter(rules.isInToday))
    }

    /// The note linked to this occurrence: its own note, or the open note of its series.
    func meetingNote(for event: CalendarEvent) -> TaskItem? {
        let notes = snapshot.allTasks.filter { $0.meeting != nil }
        return notes.first { $0.meeting?.matches(event) == true }
            ?? notes.first { !$0.isDone && $0.meeting?.series == true && $0.meeting?.event == event.externalID }
    }

    var notedEventIDs: Set<String> { Set(todayEvents.filter { meetingNote(for: $0) != nil }.map(\.id)) }

    /// Opens the note of a meeting, creating it first (in a list called "Meetings", else the Inbox).
    func openMeetingNote(for event: CalendarEvent, open: @escaping @MainActor @Sendable (ItemID) -> Void) {
        if let note = meetingNote(for: event) { return open(note.id) }
        let target: ListRef =
            snapshot.lists.first { $0.title.localizedCaseInsensitiveContains("meeting") }.map { .list($0.id) } ?? .inbox
        let recurring = events.filter { $0.externalID == event.externalID }.count > 1
        perform { store in
            let note = try await store.addMeetingNote(for: event, series: recurring, in: target)
            await MainActor.run { open(note.id) }
        }
    }

    /// The newest result of the briefing automation.
    var briefingRun: AutomationRun? {
        guard let briefing = snapshot.automations.first(where: \.briefing) else { return nil }
        return snapshot.runs.first { $0.automation == briefing.id && $0.state == .done }
    }
}

import DesignSystem
import FeaturePlanning
import FeatureTasks
import MinaCore
import SwiftUI

/// Today on iOS: planned against free time, the AI briefing, today's meetings (a tap opens or creates the note) and
/// the tasks of the day.
struct MobileToday: View {
    let model: MobileModel
    let openTask: @MainActor @Sendable (ItemID) -> Void
    @Environment(\.minaPalette) private var palette

    var body: some View {
        MobileTaskList(
            model: model, title: "Today", sections: TaskSectionBuilder(snapshot: model.snapshot).today(), addTo: nil
        ) {
            VStack(alignment: .leading, spacing: 14) {
                CapacityHeader(planned: model.plannedToday, freeMinutes: model.freeMinutesToday)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(palette.elevated, in: .capsule)
                if let run = model.briefingRun {
                    BriefingCard(run: run).transition(.opacity)
                }
                meetings
            }
            .padding(.horizontal, 4)
        }
        .task { await model.refreshCalendar() }
    }

    @ViewBuilder private var meetings: some View {
        switch model.calendarAccess {
        case .granted:
            MeetingTimelineView(
                events: model.todayEvents, calendarColors: colors, notes: model.notedEventIDs,
                onOpenNote: { model.openMeetingNote(for: $0, open: openTask) }
            )
            .padding(14)
            .background(palette.elevated, in: .rect(cornerRadius: 18, style: .continuous))
        case .notDetermined:
            Button {
                Task { await model.requestCalendarAccess() }
            } label: {
                Label("Show today's meetings", systemImage: "calendar.badge.plus")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(palette.elevated, in: .rect(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .foregroundStyle(palette.primary)
        case .denied:
            EmptyView()
        }
    }

    private var colors: [String: Color] {
        Dictionary(
            model.calendars.map { ($0.id, Color(hex: $0.colorHex) ?? .gray) }, uniquingKeysWith: { first, _ in first })
    }
}

/// The AI briefing: the agent's text with the AI accent, four lines until tapped.
struct BriefingCard: View {
    let run: AutomationRun
    @State private var expanded = false
    @Environment(\.minaPalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Briefing", systemImage: "sparkles").font(.footnote.weight(.semibold))
                Spacer()
                Text(run.started, format: .dateTime.hour().minute()).font(.footnote).monospacedDigit()
            }
            .foregroundStyle(palette.text2)
            Text(LocalizedStringKey(run.result))
                .font(.callout)
                .foregroundStyle(palette.text)
                .lineLimit(expanded ? nil : 4)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(palette.elevated, in: .rect(cornerRadius: 12, style: .continuous))
        .aiAccent()
        .contentShape(.rect)
        .onTapGesture { withAnimation(.snappy) { expanded.toggle() } }
        .accessibilityHint(expanded ? "Shows less" : "Shows the whole briefing")
    }
}

import DesignSystem
import MinaCore
import SwiftUI

extension AutomationDetailView {
    var triggerSection: some View {
        Section("Trigger") {
            Picker(
                "Trigger",
                selection: Binding(
                    get: { AutomationFormat.kind(of: automation.schedule) },
                    set: { kind in change { $0.schedule = AutomationFormat.switching($0.schedule, to: kind) } })
            ) {
                ForEach(TriggerKind.allCases, id: \.self) { kind in Text(kind.label).tag(kind) }
            }
            LabeledContent("Days") { weekdayToggles }
            switch AutomationFormat.kind(of: automation.schedule) {
            case .daily:
                timeRow("At", time: automation.schedule.at ?? (8, 0)) { time in change { $0.schedule.at = time } }
            case .repeating:
                intervalRow
                timeRow("From", time: automation.schedule.from) { time in change { $0.schedule.from = time } }
                timeRow("Until", time: automation.schedule.until) { time in change { $0.schedule.until = time } }
            }
        }
    }

    private var weekdayToggles: some View {
        HStack(spacing: 4) {
            ForEach(1...7, id: \.self) { day in
                Toggle(
                    AutomationFormat.weekdayShortNames[day - 1],
                    isOn: Binding(
                        get: { AutomationFormat.runs(on: day, days: automation.schedule.days) },
                        set: { _ in
                            change { $0.schedule.days = AutomationFormat.toggling(day, in: $0.schedule.days) }
                        })
                )
                .toggleStyle(.button)
                .controlSize(.small)
                .help("Run on \(AutomationFormat.weekdayNames[day - 1])s")
            }
        }
    }

    private var intervalRow: some View {
        Picker(
            "Every",
            selection: Binding(
                get: { automation.schedule.everyMinutes ?? 30 },
                set: { minutes in change { $0.schedule.everyMinutes = minutes } })
        ) {
            let choices = AutomationFormat.intervalChoices(current: automation.schedule.everyMinutes)
            ForEach(choices, id: \.self) { minutes in
                Text(AutomationFormat.intervalText(minutes)).tag(minutes)
            }
        }
        .help("How often the automation runs between its hours")
    }

    private func timeRow(
        _ label: String, time: (hour: Int, minute: Int), set: @escaping ((hour: Int, minute: Int)) -> Void
    ) -> some View {
        DatePicker(
            label,
            selection: Binding(
                get: { AutomationFormat.date(for: time) }, set: { set(AutomationFormat.time(of: $0)) }),
            displayedComponents: .hourAndMinute)
    }
}

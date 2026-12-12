import DesignSystem
import MinaCore
import SwiftUI

extension AutomationDetailView {
    var triggerSection: some View {
        Section("Trigger") {
            ScheduleEditor(schedule: automation.schedule) { schedule in change { $0.schedule = schedule } }
        }
    }
}

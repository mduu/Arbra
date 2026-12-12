import Foundation
import MinaCore
import MinaStore
import SwiftUI
import Testing

@testable import FeatureTasks

struct TaskSectionBuilderTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Zurich") ?? .current
        return calendar
    }()

    @Test func todayListAndLater() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 10)) ?? Date()
        let overdue = TaskItem(title: "Overdue", due: .day(year: 2026, month: 12, day: 14))
        let dueToday = TaskItem(title: "Due today", due: .day(year: 2026, month: 12, day: 16))
        let later = TaskItem(title: "Later", start: .day(year: 2026, month: 12, day: 20))
        let done = TaskItem(title: "Done", done: now)
        let snapshot = Snapshot(tasks: [.inbox: [overdue, dueToday, later, done]])
        let builder = TaskSectionBuilder(snapshot: snapshot, rules: PlanningRules(now: now, calendar: calendar))
        #expect(builder.today().map(\.id) == ["overdue", "due"])
        #expect(builder.list(.inbox, showsLater: false).map(\.id) == ["open", "done"])
        #expect(builder.list(.inbox, showsLater: true).map(\.id) == ["open", "later", "done"])
        #expect(builder.laterCount(in: .inbox) == 1)
    }
}

struct EstimateInputTests {
    /// Regression: typing something that is not an effort erased the estimate.
    @Test func invalidInputKeepsTheEstimate() {
        let current = Effort("2h")
        #expect(TaskDetailView<EmptyView>.estimate(from: "abc", current: current) == current)
        #expect(TaskDetailView<EmptyView>.estimate(from: " ", current: current) == nil)
        #expect(TaskDetailView<EmptyView>.estimate(from: "30m", current: current) == Effort("30m"))
    }
}

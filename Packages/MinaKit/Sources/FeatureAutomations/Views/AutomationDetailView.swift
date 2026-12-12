import DesignSystem
import MinaCore
import SwiftUI

/// The detail of one automation: title, trigger, the task it runs, run now or stop, and its runs (`specs/projectidea.md` §5.4).
/// Pure: the automation in, every change out through `onChange`.
public struct AutomationDetailView: View {
    let automation: Automation
    let taskTitle: String
    let taskChoices: [(id: ItemID, title: String)]
    let runs: [AutomationRun]
    let isRunning: Bool
    let onChange: (Automation) -> Void
    let onRunNow: () -> Void
    let onStop: () -> Void
    let onContinue: (AutomationRun) -> Void
    let onOpenTask: () -> Void
    let onDelete: () -> Void

    @Environment(\.minaPalette) var palette
    @State private var title = ""

    public init(
        automation: Automation, taskTitle: String, taskChoices: [(id: ItemID, title: String)], runs: [AutomationRun],
        isRunning: Bool, onChange: @escaping (Automation) -> Void, onRunNow: @escaping () -> Void,
        onStop: @escaping () -> Void, onContinue: @escaping (AutomationRun) -> Void, onOpenTask: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.automation = automation
        self.taskTitle = taskTitle
        self.taskChoices = taskChoices
        self.runs = runs
        self.isRunning = isRunning
        self.onChange = onChange
        self.onRunNow = onRunNow
        self.onStop = onStop
        self.onContinue = onContinue
        self.onOpenTask = onOpenTask
        self.onDelete = onDelete
    }

    public var body: some View {
        Form {
            Section {
                TextField("Title", text: $title, prompt: Text("Title"))
                    .labelsHidden()
                    .font(.title2.weight(.semibold))
                    .textFieldStyle(.plain)
                    .onSubmit(commitTitle)
                Toggle("Enabled", isOn: binding(\.enabled))
                    .help("Turned off, the automation keeps its runs but does not run on its schedule")
            }
            triggerSection
            taskSection
            runsSection
            Section {
                Button("Delete Automation", role: .destructive, action: onDelete)
                    .help("Delete the automation; its task and past runs stay")
            }
        }
        .formStyle(.grouped)
        .onAppear { title = automation.title }
        .onChange(of: automation) { old, new in
            if old.id != new.id || title == old.title { title = new.title }
        }
        .onDisappear(perform: commitTitle)
    }

    private var taskSection: some View {
        Section("Task") {
            HStack {
                Picker("Runs", selection: binding(\.task)) {
                    ForEach(taskChoices, id: \.id) { choice in Text(choice.title).tag(choice.id) }
                    if !taskChoices.contains(where: { $0.id == automation.task }) {
                        Text(taskTitle).tag(automation.task)
                    }
                }
                .help("The task brings the prompt, the context, the allowed tools and the limits")
                Button("Open Task", action: onOpenTask)
                    .help("Show the task this automation runs")
            }
            Toggle("Shows on Today as the briefing", isOn: binding(\.briefing))
                .help("The latest result of this automation shows on top of Today")
            HStack {
                TimelineView(.everyMinute) { context in
                    Text(
                        AutomationFormat.nextRun(
                            automation.schedule.next(after: context.date), now: context.date,
                            enabled: automation.enabled)
                    )
                    .foregroundStyle(palette.text2)
                }
                Spacer()
                if isRunning {
                    Button("Stop", role: .destructive, action: onStop)
                        .help("Stop the running run")
                } else {
                    Button("Run Now", action: onRunNow)
                        .help("Run the task now, outside the schedule")
                }
            }
        }
    }

    private var runsSection: some View {
        Section("Runs") {
            if runs.isEmpty {
                Text("No runs yet. Run Now starts the first one.")
                    .font(.caption)
                    .foregroundStyle(palette.text2)
            }
            ForEach(AutomationFormat.newestFirst(runs)) { run in
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 8) {
                        RunResultText(run: run)
                        Button("Continue as Session") { onContinue(run) }
                            .disabled(run.session == nil)
                            .help(
                                run.session == nil
                                    ? "This run has no Claude Code session to resume"
                                    : "Resume the run as an interactive session to ask follow-up questions")
                    }
                    .padding(.vertical, 4)
                } label: {
                    RunSummaryLine(run: run)
                }
            }
        }
    }

    // MARK: Helpers

    func binding<Value>(_ keyPath: WritableKeyPath<Automation, Value>) -> Binding<Value> {
        Binding(get: { automation[keyPath: keyPath] }, set: { value in change { $0[keyPath: keyPath] = value } })
    }

    func change(_ edit: (inout Automation) -> Void) {
        var updated = automation
        edit(&updated)
        if updated != automation { onChange(updated) }
    }

    private func commitTitle() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != automation.title else { return }
        change { $0.title = trimmed }
    }
}

#Preview("Daily") {
    AutomationDetailView(
        automation: AutomationFixtures.morning, taskTitle: "Write the morning briefing",
        taskChoices: AutomationFixtures.taskChoices,
        runs: [AutomationFixtures.failedRun, AutomationFixtures.doneRun], isRunning: false, onChange: { _ in },
        onRunNow: {}, onStop: {}, onContinue: { _ in }, onOpenTask: {}, onDelete: {}
    )
    .frame(width: 480, height: 820)
}

#Preview("Repeating, running") {
    AutomationDetailView(
        automation: AutomationFixtures.alerts, taskTitle: "Check new alerts",
        taskChoices: AutomationFixtures.taskChoices,
        runs: [AutomationFixtures.runningRun], isRunning: true, onChange: { _ in }, onRunNow: {}, onStop: {},
        onContinue: { _ in }, onOpenTask: {}, onDelete: {}
    )
    .frame(width: 480, height: 720)
}

#Preview("No runs") {
    AutomationDetailView(
        automation: AutomationFixtures.alerts, taskTitle: "Check new alerts", taskChoices: [], runs: [],
        isRunning: false, onChange: { _ in }, onRunNow: {}, onStop: {}, onContinue: { _ in }, onOpenTask: {},
        onDelete: {}
    )
    .frame(width: 480, height: 640)
}

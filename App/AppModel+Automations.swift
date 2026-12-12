import AgentAccess
import FeatureAutomations
import FeatureSessions
import Foundation
import MinaCore
import MinaStore
import Platform

/// Automations: a trigger runs a task headless (specs/projectidea.md §5.4). Runs in the app for now; the background
/// helper that runs them while the app is closed follows (specs/roadmap.md).
extension AppModel {
    var selectedAutomation: Automation? {
        selectedAutomationID.flatMap { id in snapshot.automations.first { $0.id == id } }
    }

    func runs(of automation: ItemID) -> [AutomationRun] { snapshot.runs.filter { $0.automation == automation } }

    /// The newest result of the briefing automation, for *Today*.
    var briefingRun: AutomationRun? {
        guard let briefing = snapshot.automations.first(where: \.briefing) else { return nil }
        return snapshot.runs.first { $0.automation == briefing.id && $0.state == .done }
    }

    // MARK: Scheduling

    /// Arms one timer for the next due run of any enabled automation (no polling), and catches up a run missed
    /// while the Mac slept or Mina was closed.
    func scheduleAutomations(now: Date = Date()) {
        automationTimer?.cancel()
        let enabled = snapshot.automations.filter(\.enabled)
        for automation in enabled where !runningAutomations.contains(automation.id) {
            guard let previous = automation.schedule.previous(before: now) else { continue }
            let lastRun = runs(of: automation.id).first?.started ?? .distantPast
            if lastRun < previous, now.timeIntervalSince(previous) < 6 * 3600 { runAutomation(automation) }
        }
        let next = enabled.compactMap { automation in automation.schedule.next(after: now).map { (automation, $0) } }
            .min { $0.1 < $1.1 }
        guard let (automation, date) = next else { return }
        automationTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(1, date.timeIntervalSinceNow)))
            guard !Task.isCancelled, let self else { return }
            runAutomation(automation)
            scheduleAutomations(now: Date().addingTimeInterval(1))
        }
    }

    // MARK: Running

    func runAutomation(_ automation: Automation) {
        guard !runningAutomations.contains(automation.id), let store, let host else { return }
        guard let task = snapshot.task(automation.task) else {
            errorMessage = "The task of “\(automation.title)” was not found."
            return
        }
        guard let claude = ClaudeLocator.find() else {
            errorMessage = "Claude Code was not found."
            return
        }
        runningAutomations.insert(automation.id)
        let contexts = snapshot.effectiveContexts(of: task).compactMap { snapshot.context($0.id) }
        let prompt =
            SessionPrompt.make(task: task, contexts: contexts, topics: snapshot.topics) + "\n\n" + Self.automationNote
        let tools = contexts.flatMap(\.run.tools)
        let limit = contexts.compactMap(\.run.limitMinutes).max() ?? 30
        let started = Date()
        var run = AutomationRun(
            id: AutomationRun.makeID(automation: automation.id, at: started), automation: automation.id, task: task.id,
            started: started)
        Task {
            try? await store.writeRun(run, hostID: host.id)
            snapshot = await store.current
            var arguments = await automationMCPArguments(task: task.id, automation: automation.id)
            if !tools.isEmpty { arguments += ["--allowedTools", tools.joined(separator: ",")] }
            arguments += Self.extraClaudeArguments + [prompt]
            let directory = await automationDirectory(contexts: contexts, task: task)
            let progress = await automationRunner.run(
                AutomationRunner.Request(
                    automation: automation.id, claude: claude, arguments: arguments, directory: directory,
                    limitMinutes: limit))
            run.finished = Date()
            run.state = progress.state
            run.session = progress.session
            run.result = progress.result ?? progress.limitMessage ?? ""
            try? await store.writeRun(run, hostID: host.id)
            snapshot = await store.current
            runningAutomations.remove(automation.id)
            automationFinished(automation, run: run)
        }
    }

    func stopAutomation(_ automation: Automation) {
        let runner = automationRunner
        Task { await runner.stop(automation.id) }
    }

    /// Continues a run as an interactive session in the app (`claude --resume`).
    func continueRun(_ run: AutomationRun) {
        guard let session = run.session, let claude = ClaudeLocator.find() else { return }
        do {
            let request = SessionHub.Request(
                taskID: run.task, directory: FileManager.default.homeDirectoryForCurrentUser, prompt: "",
                claude: claude, resume: session)
            let (record, launch) = try sessions.begin(request)
            terminals.start(
                id: record.id, executable: launch.executable, arguments: launch.arguments,
                environment: launch.environment,
                directory: launch.directory,
                onExit: { [weak self] code in self?.sessions.ended(record.id, exitCode: code) })
            reveal(run.task)
        } catch {
            errorMessage = "The run could not be continued: \(error)"
        }
    }

    private func automationFinished(_ automation: Automation, run: AutomationRun) {
        switch run.state {
        case .done:
            notify(title: automation.title, body: "The result waits for your review.", taskID: automation.task)
        case .limited:
            notify(title: "Claude limit reached", body: "\(automation.title) did not run to the end.", taskID: nil)
        default:
            notify(title: automation.title, body: "The run failed.", taskID: automation.task)
            let recent = runs(of: automation.id).prefix(2)
            if recent.count == 2, recent.allSatisfy({ $0.state == .failed }) {
                quickAdd("Automation “\(automation.title)” failed twice")
            }
        }
    }

    private func automationDirectory(contexts: [ContextItem], task: TaskItem) async -> URL {
        guard
            let repository = contexts.lazy.compactMap(\.workingRepository).first
                ?? contexts.lazy.flatMap(\.repositories).first,
            let folder = try? await WorktreeManager().prepare(repository, taskID: task.id, title: task.title)
        else { return FileManager.default.homeDirectoryForCurrentUser }
        await Self.trust(folder)
        return folder
    }

    private func automationMCPArguments(task: ItemID, automation: ItemID) async -> [String] {
        guard let mcpHost, let mcpURL, let host else { return [] }
        let token = await mcpHost.register(scope: CommandScope(taskID: task, hostID: host.id, automationID: automation))
        let file = FileManager.default.temporaryDirectory.appending(path: "mina-mcp-\(UUID().uuidString).json")
        guard
            (try? Data(MCPServerHost.claudeMCPConfig(url: mcpURL, token: token).utf8).write(to: file, options: .atomic))
                != nil
        else { return [] }
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        return ["--mcp-config", file.path]
    }

    static let automationNote = """
        This is an automation run without a terminal: nobody can answer you here. Use Mina's tools: \
        automation_state_get / automation_state_set to remember where you left off, task_add (with source_key) for \
        new work, ask_user if you must ask. End with a short result for review.
        """

    // MARK: Editing

    func addAutomation(for task: TaskItem? = nil) {
        guard let task = task ?? snapshot.allTasks.first(where: { !$0.isDone }) else {
            errorMessage = "Create the task the automation should run first."
            return
        }
        perform { store in
            let automation = try await store.addAutomation(
                title: task.title, task: task.id, schedule: Schedule(days: [1, 2, 3, 4, 5], at: (8, 0)))
            await MainActor.run {
                self.selection = .automations
                self.selectedAutomationID = automation.id
                self.scheduleAutomations()
            }
        }
    }

    func update(_ automation: Automation) {
        perform { store in
            try await store.update(automation)
            await MainActor.run { self.scheduleAutomations() }
        }
    }

    func deleteAutomation(_ automation: Automation) {
        selectedAutomationID = nil
        perform { try await $0.deleteAutomation(automation.id) }
    }

    /// The daily briefing template (specs/projectidea.md §5.9): a task with the prompt and a weekday automation.
    func createBriefing() {
        perform { store in
            let task = try await store.addTask(title: "Daily briefing", to: .inbox) { task in
                task.body = """
                    Write my briefing for today in at most 12 lines: use plan_read (today, and on Mondays the week). \
                    What matters most, what should start now to be ready in time, which meetings have no note yet, \
                    and whether the planned work fits the free time. Plain Markdown, no greeting.
                    """
            }
            let automation = try await store.addAutomation(
                title: "Daily briefing", task: task.id, schedule: Schedule(days: [1, 2, 3, 4, 5], at: (7, 45)),
                briefing: true)
            await MainActor.run {
                self.selection = .automations
                self.selectedAutomationID = automation.id
                self.scheduleAutomations()
            }
        }
    }

    /// Rows of the automations list.
    var automationRows: [AutomationRow] {
        snapshot.automations.map { automation in
            let last = runs(of: automation.id).first
            return AutomationRow(
                id: automation.id, title: automation.title, schedule: automation.schedule.summary,
                next: automation.enabled ? automation.schedule.next(after: Date()) : nil, lastState: last?.state,
                lastRun: last?.started,
                enabled: automation.enabled, isRunning: runningAutomations.contains(automation.id))
        }
    }
}

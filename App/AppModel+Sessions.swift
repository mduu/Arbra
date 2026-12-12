import AgentAccess
import AppKit
import FeatureActivity
import FeatureHosts
import FeatureSessions
import Foundation
import MinaCore
import MinaStore
import OSLog
import Platform
import UserNotifications

/// Claude Code sessions linked to their tasks (specs/projectidea.md §5.3, specs/session_host.md §2).
extension AppModel {
    /// Starts a session for a task: in a worktree of its working repository, with its context as the opening prompt.
    /// `remoteControl` overrides what the task inherits (the start button's menu).
    func startSession(for task: TaskItem, remoteControl override: Bool? = nil) {
        guard let claude = ClaudeLocator.find() else {
            errorMessage = "Claude Code was not found. Install it (claude.com/code) and try again."
            return
        }
        let effective = snapshot.effectiveContexts(of: task)
        let contexts = effective.compactMap { snapshot.context($0.id) }
        let repository =
            contexts.lazy.compactMap(\.workingRepository).first ?? contexts.lazy.flatMap(\.repositories).first
        let prompt = SessionPrompt.make(task: task, contexts: contexts, topics: snapshot.topics)
        Task {
            do {
                var directory = FileManager.default.homeDirectoryForCurrentUser
                var worktree: URL?
                if let repository {
                    let folder = try await WorktreeManager().prepare(repository, taskID: task.id, title: task.title)
                    await Self.trust(folder)
                    directory = folder
                    worktree = folder
                }
                let mcp = await mcpArguments(for: task.id)
                let remote = await remoteControlArguments(for: task, override: override, claude: claude)
                let request = SessionHub.Request(
                    taskID: task.id, directory: directory, worktree: worktree, prompt: prompt, claude: claude,
                    extraArguments: mcp + remote + Self.extraClaudeArguments)
                let begun = try sessions.begin(request)
                if !remote.isEmpty { remoteSessions.insert(begun.0.id) }
                launch(begun)
            } catch {
                errorMessage = "The session could not start: \(error)"
            }
        }
    }

    /// Continues a session that ended (Mina quit, stopped): `claude --resume` in the same folder.
    func resumeSession(_ record: SessionRecord) {
        guard let claude = ClaudeLocator.find(), let agentID = record.agentSessionID else {
            errorMessage = "This session cannot be resumed."
            return
        }
        do {
            let request = SessionHub.Request(
                taskID: record.taskID, directory: record.directory, worktree: record.worktree, prompt: "",
                claude: claude,
                resume: agentID)
            launch(try sessions.begin(request))
        } catch {
            errorMessage = "The session could not resume: \(error)"
        }
    }

    /// `MINA_CLAUDE_ARGS` adds arguments to every session (checks: `--model haiku`). Split on spaces.
    static var extraClaudeArguments: [String] {
        (ProcessInfo.processInfo.environment["MINA_CLAUDE_ARGS"] ?? "").split(separator: " ").map(String.init)
    }

    /// `--start-session=<task id>` starts a session at launch (end-to-end checks).
    func applyStartSessionArgument(_ arguments: [String] = CommandLine.arguments) {
        guard
            let id = arguments.first(where: { $0.hasPrefix("--start-session=") }).flatMap({
                ItemID(String($0.dropFirst(16)))
            }),
            let task = snapshot.task(id)
        else { return }
        startSession(for: task)
    }

    private func launch(_ started: (SessionRecord, SessionLaunch)) {
        let (record, spec) = started
        terminals.start(
            id: record.id, executable: spec.executable, arguments: spec.arguments, environment: spec.environment,
            directory: spec.directory,
            onExit: { [weak self] code in self?.sessions.ended(record.id, exitCode: code) })
        selectedTaskID = record.taskID
        if CommandLine.arguments.contains("--detach-terminal") { terminalWindowRequest = record.id }
    }

    func stopSession(_ record: SessionRecord) {
        terminals.terminate(record.id)
        sessions.stopped(record.id)
    }

    func stopAllSessions() {
        for record in sessions.active { stopSession(record) }
    }

    /// Hands the session to the external terminal (`claude --resume` there); it ends in Mina.
    func continueExternally(_ record: SessionRecord) {
        guard let claude = ClaudeLocator.find(), let agentID = record.agentSessionID else {
            errorMessage = "This session cannot be continued yet: Claude Code has not reported its id."
            return
        }
        let terminal = TerminalPreferences.externalTerminal(in: .standard)
        stopSession(record)
        Task {
            do {
                try await ExternalTerminalLauncher().run(
                    executable: claude, arguments: ["--resume", agentID], in: record.directory,
                    bundleIdentifier: terminal.bundleIdentifier)
            } catch {
                errorMessage = "The external terminal could not open: \(error)"
            }
        }
    }

    /// Reacts to a session's new state: the host's status file and, when it needs the user or ends, a notification.
    func sessionChanged(_ record: SessionRecord, previous: SessionState?) {
        guard let store, let host else { return }
        let title = snapshot.task(record.taskID)?.title
        Task { try? await store.writeStatus(hostID: host.id, record: record, title: title) }
        guard previous != record.state, previous != nil else { return }
        switch record.state {
        case .needsYou:
            notify(title: title ?? "Session", body: record.question ?? "Needs your answer", taskID: record.taskID)
        case .failed: notify(title: title ?? "Session", body: "The session failed", taskID: record.taskID)
        case .limited:
            notify(
                title: "Claude limit reached", body: record.question ?? "Agent work pauses until the reset.",
                taskID: nil)
        default: break
        }
        if record.state == .limited { Task { await usage.refresh() } }
    }

    func notify(title: String, body: String, taskID: ItemID?) {
        guard !NSApp.isActive else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.categoryIdentifier = "task"
        if let taskID { content.userInfo = ["taskID": taskID.rawValue] }
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "session-\(UUID())", content: content, trigger: nil))
    }

    // MARK: Agent proposals

    func acceptProposedSteps(_ status: HostStatus) {
        perform { try await $0.acceptProposedSteps(hostID: status.hostID, taskID: status.taskID) }
        Task { await reload() }
    }

    func acceptProposedEstimate(_ status: HostStatus) {
        perform { try await $0.acceptProposedEstimate(hostID: status.hostID, taskID: status.taskID) }
        Task { await reload() }
    }

    func dismissAgentNotes(_ status: HostStatus) {
        perform { try await $0.dismissStatusSection("Notes", hostID: status.hostID, taskID: status.taskID) }
        Task { await reload() }
    }

    // MARK: Agent access

    /// Starts the one MCP server of the app (specs/architecture.md §6): loopback HTTP, a token per session.
    func startAgentAccess(store: ContainerStore) async {
        let table = CommandTable(
            store: store,
            onAsk: { [weak self] taskID, question in
                await MainActor.run { self?.agentAsked(taskID: taskID, question: question) }
            },
            meetings: { [weak self] start, end in
                await MainActor.run { self?.events.filter { $0.start >= start && $0.start < end } ?? [] }
            })
        let host = MCPServerHost(table: table)
        do {
            mcpURL = try await host.start()
            mcpHost = host
        } catch {
            errorMessage = "Mina's MCP server did not start: \(error)"
        }
    }

    /// `--mcp-config` for a session: Mina's server with a token scoped to the task.
    private func mcpArguments(for taskID: ItemID) async -> [String] {
        guard let mcpHost, let mcpURL, let host else { return [] }
        let token = await mcpHost.register(scope: CommandScope(taskID: taskID, hostID: host.id))
        let file = FileManager.default.temporaryDirectory.appending(path: "mina-mcp-\(UUID().uuidString).json")
        do {
            try Data(MCPServerHost.claudeMCPConfig(url: mcpURL, token: token).utf8).write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        } catch {
            return []
        }
        return ["--mcp-config", file.path]
    }

    private func agentAsked(taskID: ItemID, question: String) {
        notify(title: snapshot.task(taskID)?.title ?? "Question", body: question, taskID: taskID)
        Task { await reload() }
    }

    // MARK: Hosts

    /// Writes this host's file every few minutes (not every second: each write costs iCloud traffic).
    func startHeartbeat() {
        heartbeat = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(300))
                guard let self, let store = self.store, let host = self.host else { return }
                try? await store.writeHost(id: host.id, name: host.name)
            }
        }
    }

    /// Starts sessions for tasks this Mac should pick up (product rule 4). Called after every change of the index.
    func pickUpTasks() {
        guard let host, store != nil else { return }
        let contexts = Dictionary(uniqueKeysWithValues: snapshot.contexts.map { ($0.id, $0) })
        for task in snapshot.allTasks where task.run && !task.isDone {
            let effective = snapshot.effectiveContexts(of: task)
            let resolved = ContextResolver.host(of: effective, contexts: contexts).host
            let allowed = effective.contains {
                contexts[$0.id]?.host == host.id && contexts[$0.id]?.run.allowed == true
            }
            let claimed = snapshot.statuses[task.id] != nil || sessions.latest(of: task.id) != nil
            if PickupRules.shouldPickUp(
                task: task, hostID: host.id, host: resolved, runAllowed: allowed, claimed: claimed)
            {
                startSession(for: task)
            }
        }
    }

    /// Rows for the Hosts view.
    var hostRows: [HostRowData] {
        snapshot.hosts.map { info in
            let running = snapshot.statuses.values.filter { $0.hostID == info.id && $0.state.isActive }
            let work = running.compactMap { status in
                snapshot.task(status.taskID).map { "\($0.title) · \(status.state.label)" }
            }
            return HostRowData(
                id: info.id, name: info.name, isOnline: info.isOnline() || info.id == host?.id,
                isThisMac: info.id == host?.id,
                lastSeen: info.lastSeen, agents: info.agents, work: work.sorted())
        }
    }

    /// Marks a Mina worktree as trusted in Claude Code's configuration, off the main actor.
    nonisolated static func trust(_ folder: URL) async {
        await Task.detached(priority: .utility) {
            do { try ClaudeTrust().trust(folder) } catch {
                Logger(subsystem: "com.marcduerst.mina", category: "trust").error("Trust failed: \(error)")
            }
        }.value
    }

    // MARK: Remote Control

    /// What the task inherits for Remote Control, without its own setting (for "Inherit (…)").
    func inheritedRemoteControl(of task: TaskItem) -> InheritedValue<Bool> {
        var inheriting = task
        inheriting.remoteControl = nil
        return snapshot.remoteControl(of: inheriting)
    }

    /// `--remote-control <task title>` when the task (or the start menu) asks for it and this Claude Code offers it.
    private func remoteControlArguments(for task: TaskItem, override: Bool?, claude: String) async -> [String] {
        guard override ?? snapshot.remoteControl(of: task).value else { return [] }
        if claudeCapabilities == nil { claudeCapabilities = await ClaudeCapabilities.detect(claude: claude) }
        guard claudeCapabilities?.remoteControl == true else {
            errorMessage = "This Claude Code has no Remote Control; the session started without it."
            return []
        }
        return ["--remote-control", String(task.title.prefix(60))]
    }

    func setRemoteControl(_ on: Bool?) {
        perform { try await $0.setRemoteControl(on) }
    }
}

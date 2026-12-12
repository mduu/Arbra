import DesignSystem
import FeaturePlanning
import FeatureSessions
import FeatureUpdates
import Platform
import ServiceManagement
import SwiftUI

/// App entry point. The `App` target is the composition root: it wires the feature slices together.
@main
struct MinaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel()
    @State private var updates = UpdateModel.live()

    var body: some Scene {
        WindowGroup("Mina", id: "main") {
            RootView(model: model)
                .frame(minWidth: 1100, minHeight: 640)
                .overlay(alignment: .topTrailing) { UpdatePanel(model: updates) }
                .environment(updates)
                .minaTheme(model.theme)
                .task { updates.startAutomaticChecks() }
                .task {
                    appDelegate.model = model
                    await model.start()
                }
                .background(QuickCaptureHotKey(model: model))
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("Find…") { model.showsCommandPalette = true }
                    .keyboardShortcut("k", modifiers: .command)
            }
            AboutCommands()
            UpdateCommands(model: updates)
        }

        AboutWindow(updates: updates, theme: model.theme)

        WindowGroup("Session", id: "terminal", for: UUID.self) { $id in
            if let id {
                TerminalWindow(model: model, id: id)
                    .minaTheme(model.theme)
            }
        }
        .defaultSize(width: 820, height: 520)

        Window("Quick Capture", id: "quick-capture") {
            QuickCaptureCaptureWindow(model: model)
                .minaTheme(model.theme)
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .defaultPosition(.center)

        MenuBarExtra {
            MenuBarContent(model: model)
                .minaTheme(model.theme)
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(model: model)
                .minaTheme(model.theme)
        }
    }
}

/// The quick capture window: closes itself after adding.
private struct QuickCaptureCaptureWindow: View {
    let model: AppModel
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        QuickCaptureView(model: model) { dismissWindow(id: "quick-capture") }
    }
}

/// Registers ⌃⌥Space for quick capture while the app runs.
private struct QuickCaptureHotKey: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow
    @State private var hotKey: GlobalHotKey?

    var body: some View {
        Color.clear.onAppear {
            guard hotKey == nil else { return }
            hotKey = GlobalHotKey(
                keyCode: GlobalHotKey.quickCapture.keyCode, modifiers: GlobalHotKey.quickCapture.modifiers
            ) {
                NSApp.activate()
                openWindow(id: "quick-capture")
            }
        }
    }
}

/// The menu bar icon: it pulses gently while sessions run and shows how many need you (nothing runs unseen).
private struct MenuBarLabel: View {
    let model: AppModel

    var body: some View {
        let active = model.sessions.active.count
        let needing = model.sessions.needingYou.count
        HStack(spacing: 2) {
            Image(systemName: active > 0 ? "checklist.checked" : "checklist")
                .symbolEffect(.pulse, options: .repeating, isActive: active > 0)
            if needing > 0 { Text("\(needing)") }
        }
        .help(active > 0 ? "\(active) session(s) running" : "Mina")
    }
}

/// The menu bar item: the current or next meeting with its note, and quick capture.
private struct MenuBarContent: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RunningSessionsMenu(model: model)
            if let meeting = model.currentOrNextMeeting {
                Button {
                    model.openMeetingNote(for: meeting)
                } label: {
                    HStack {
                        Image(systemName: model.meetingNote(for: meeting) == nil ? "square.and.pencil" : "note.text")
                        VStack(alignment: .leading, spacing: 1) {
                            Text(meeting.title).lineLimit(1)
                            Text(
                                meeting.start <= Date()
                                    ? "Now" : meeting.start.formatted(date: .omitted, time: .shortened)
                            )
                            .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(model.meetingNote(for: meeting) == nil ? "Add note" : "Open note").font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help("Open the note of this meeting in a floating window")
                Divider()
            }
            QuickCaptureView(model: model)
        }
        .frame(width: 460)
    }
}

/// Settings: theme (written to mina.md, so the iOS app follows it) and calendars (this device).
private struct SettingsView: View {
    let model: AppModel

    var body: some View {
        TabView {
            Form {
                Picker("Theme", selection: Binding(get: { model.theme }, set: { model.setTheme($0) })) {
                    ForEach(MinaTheme.allCases) { theme in Text(theme.displayName).tag(theme) }
                }
                .pickerStyle(.radioGroup)
                Text("Quick capture: ⌃⌥Space from anywhere, or the menu bar item.")
                    .font(.caption).foregroundStyle(.secondary)
                TerminalSettingsView()
                UpdateSettingsSection()
                Section("Sessions") {
                    Toggle(
                        "Start sessions with Remote Control",
                        isOn: Binding(
                            get: { model.snapshot.remoteControl ?? false }, set: { model.setRemoteControl($0) }))
                    Text("Follow and answer sessions in the Claude app. Groups, lists and tasks can say otherwise.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Automations") {
                    Toggle(
                        "Run automations while Mina is closed",
                        isOn: Binding(
                            get: { model.helperStatus == .enabled || model.helperStatus == .requiresApproval },
                            set: { model.setHelper(on: $0) }))
                    Text(model.helperStatusText).font(.caption).foregroundStyle(.secondary)
                    if model.helperStatus == .requiresApproval {
                        Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                    }
                }
                Section("Briefing") {
                    Button("Create Daily Briefing") { model.createBriefing() }
                        .help(
                            "A task with the briefing prompt and an automation every weekday at 7:45; its result shows on Today"
                        )
                }
                Section("Personal context") {
                    if model.snapshot.contexts.isEmpty {
                        Text(
                            "Create a context (for example “Me”: your role, tools and tone) under Contexts; "
                                + "it can then apply to everything."
                        )
                        .font(.caption).foregroundStyle(.secondary)
                    }
                    ForEach(model.snapshot.contexts) { context in
                        Toggle(
                            context.name,
                            isOn: Binding(
                                get: { model.snapshot.personalContexts.contains(context.id) },
                                set: { isOn in
                                    var ids = model.snapshot.personalContexts
                                    if isOn { ids.append(context.id) } else { ids.removeAll { $0 == context.id } }
                                    model.setPersonalContexts(ids)
                                }))
                    }
                    Text("Every list and task inherits these; a list or task can remove them.").font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(24)
            .tabItem { Label("General", systemImage: "gearshape") }

            ScrollView {
                CalendarSettingsView(
                    calendars: model.calendars, groups: model.snapshot.groups, mine: model.myCalendarIDs,
                    groupOf: model.calendarGroups, accessGranted: model.calendarAccess == .granted,
                    onRequestAccess: { Task { await model.requestCalendarAccess() } },
                    onToggle: { model.setCalendar($0, mine: $1) }, onGroup: { model.setCalendar($0, group: $1) }
                )
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .tabItem { Label("Calendars", systemImage: "calendar") }
        }
        .frame(width: 520, height: 380)
    }
}

/// Asks before quitting while sessions run (specs/session_host.md §2: nothing runs unseen).
final class AppDelegate: NSObject, NSApplicationDelegate {
    var model: AppModel?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        MainActor.assumeIsolated {
            guard let model, !model.sessions.active.isEmpty else { return .terminateNow }
            let titles = model.sessions.active.compactMap { model.snapshot.task($0.taskID)?.title }
            let alert = NSAlert()
            alert.messageText =
                titles.count == 1 ? "A session is still running" : "\(titles.count) sessions are still running"
            alert.informativeText =
                titles.prefix(5).map { "• " + $0 }.joined(separator: "\n")
                + "\n\nStopping ends them; you can resume them later from their task."
            alert.addButton(withTitle: "Stop All and Quit")
            alert.addButton(withTitle: "Cancel")
            guard alert.runModal() == .alertFirstButtonReturn else { return .terminateCancel }
            model.stopAllSessions()
            return .terminateNow
        }
    }
}

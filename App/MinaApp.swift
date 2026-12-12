import DesignSystem
import FeaturePlanning
import Platform
import SwiftUI

/// App entry point. The `App` target is the composition root: it wires the feature slices together.
@main
struct MinaApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup("Mina", id: "main") {
            RootView(model: model)
                .frame(minWidth: 1100, minHeight: 640)
                .minaTheme(model.theme)
                .task { await model.start() }
                .background(QuickCaptureHotKey(model: model))
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("Find…") { model.showsCommandPalette = true }
                    .keyboardShortcut("k", modifiers: .command)
            }
        }

        Window("Quick Capture", id: "quick-capture") {
            QuickCaptureCaptureWindow(model: model)
                .minaTheme(model.theme)
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .defaultPosition(.center)

        MenuBarExtra("Mina", systemImage: "checklist") {
            MenuBarContent(model: model)
                .minaTheme(model.theme)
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

/// The menu bar item: the current or next meeting with its note, and quick capture.
private struct MenuBarContent: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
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

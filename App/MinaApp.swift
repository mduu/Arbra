import DesignSystem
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
            QuickCaptureView(model: model)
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

/// Settings: the theme (written to mina.md, so the iOS app follows it).
private struct SettingsView: View {
    let model: AppModel

    var body: some View {
        Form {
            Picker("Theme", selection: Binding(get: { model.theme }, set: { model.setTheme($0) })) {
                ForEach(MinaTheme.allCases) { theme in Text(theme.displayName).tag(theme) }
            }
            .pickerStyle(.radioGroup)
            Text("Quick capture: ⌃⌥Space from anywhere, or the menu bar item.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 380)
    }
}

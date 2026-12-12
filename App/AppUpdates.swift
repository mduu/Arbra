import AppKit
import DesignSystem
import FeatureUpdates
import MinaCore
import SwiftUI

extension UpdateModel {
    /// The app's update model: GitHub releases of `mduu/mina`, or the fixture with `--update=<state>` (demo and
    /// screenshots, see `DemoUpdates`).
    static func live(arguments: [String] = CommandLine.arguments) -> UpdateModel {
        let demo = arguments.first { $0.hasPrefix("--update=") }.map { String($0.dropFirst("--update=".count)) }
        let version =
            Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? MinaVersion.current
        let model = UpdateModel(
            fetcher: demo == nil ? GitHubReleaseFetcher() : DemoReleaseFetcher(),
            installer: demo == nil ? SystemUpdateInstaller() : DemoUpdateInstaller(),
            currentVersion: ReleaseVersion(version))
        if let state = demo.flatMap(DemoUpdates.state(named:)) {
            model.present(state.state, card: state.card)
        }
        return model
    }
}

/// *Mina → About Mina* opens Mina's own About window; *Help → Mina on GitHub* the project page.
struct AboutCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Mina") { openWindow(id: AboutWindow.id) }
        }
        CommandGroup(after: .help) {
            Button("Mina on GitHub") {
                guard let url = AboutWindow.projectURL else { return }
                NSWorkspace.shared.open(url)
            }
        }
    }
}

/// The About window: fixed size, no title bar, the theme canvas up to the window edges.
struct AboutWindow: Scene {
    static let id = "about"
    static let projectURL = URL(string: "https://github.com/mduu/mina")
    static let licenseURL = URL(string: "https://github.com/mduu/mina/blob/main/LICENSE")
    static let authorURL = URL(string: "https://marcduerst.com")

    let updates: UpdateModel
    let theme: MinaTheme

    var body: some Scene {
        Window("About Mina", id: Self.id) {
            AboutView(
                icon: Image(nsImage: NSApplication.shared.applicationIconImage),
                version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                    ?? MinaVersion.current,
                build: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
                copyright: Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String
                    ?? "© Marc Dürst",
                author: "Marc Dürst",
                authorURL: Self.authorURL,
                projectURL: Self.projectURL,
                licenseURL: Self.licenseURL,
                checkForUpdates: { Task { await updates.check(userInitiated: true) } }
            )
            .fixedSize()
            .minaTheme(theme)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .windowBackgroundDragBehavior(.enabled)
        .defaultPosition(.center)
        .restorationBehavior(.disabled)
        // Opened from the Mina menu (About Mina), not listed again in the Window menu.
        .commandsRemoved()
    }
}

/// The sidebar line for an update put off with *Later*; reads the model from the environment (set in `MinaApp`).
struct UpdateSidebarFooterItem: View {
    @Environment(UpdateModel.self) private var updates: UpdateModel?

    var body: some View {
        if let updates { UpdateSidebarItem(model: updates) }
    }
}

/// *Settings → General → Updates*: the setting `UpdateModel.automaticallyChecks` reads.
struct UpdateSettingsSection: View {
    @AppStorage(UpdateModel.automaticKey) private var automaticallyChecks = true

    var body: some View {
        Section("Updates") {
            Toggle("Check for updates automatically", isOn: $automaticallyChecks)
                .help("Looks for a new release on GitHub at launch and once a day; Mina ▸ Check for Updates… asks now")
        }
    }
}

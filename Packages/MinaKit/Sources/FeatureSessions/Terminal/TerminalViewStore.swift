import AppKit
import DesignSystem
import Foundation
import OSLog
import Observation
import Platform
@preconcurrency import SwiftTerm

/// Keeps one PTY terminal view per session alive, independent of the SwiftUI hierarchy, so sessions survive
/// navigating between tasks (specs/architecture.md §5.4). Views are keyed by the session's id.
@MainActor
@Observable
public final class TerminalViewStore {
    @ObservationIgnored private var views: [UUID: MinaTerminalView] = [:]
    @ObservationIgnored private var delegates: [UUID: SessionDelegate] = [:]
    /// Sessions whose process runs (observed: views show and hide with it).
    public private(set) var running: Set<UUID> = []
    /// Sessions with a terminal view, running or ended (the ended ones still show their output).
    public private(set) var sessions: Set<UUID> = []
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let logger = Logger(subsystem: "com.marcduerst.mina", category: "terminal")

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Starts `executable` with `arguments` in a PTY in `directory`. `environment` is added to the app's
    /// environment, cleaned of the variables of a Claude Code or tmux session Mina was started from. Does nothing
    /// when the session already runs.
    /// - Parameters:
    ///   - onExit: called on the main actor when the process ends, with its exit code (-1 when unknown).
    ///   - onBell: called on the main actor when the program rings the bell (a *needs you* signal), with whether
    ///     Mina is the active app.
    public func start(  // swiftlint:disable:this function_parameter_count
        id: UUID, executable: String, arguments: [String], environment: [String: String], directory: URL,
        onExit: @escaping (Int32) -> Void, onBell: @escaping (_ appIsActive: Bool) -> Void = { _ in }
    ) {
        guard !running.contains(id) else { return }
        views[id]?.removeFromSuperview()
        let view = MinaTerminalView(frame: NSRect(x: 0, y: 0, width: 640, height: 240))
        view.font = TerminalFonts.preferred(
            size: TerminalPreferences.fontSize(defaults.double(forKey: TerminalPreferences.fontSizeKey)))
        Self.configure(view, leftOptionIsMeta: defaults.bool(forKey: TerminalPreferences.leftOptionIsMetaKey))
        let delegate = SessionDelegate { [weak self] code in
            self?.running.remove(id)
            onExit(code ?? -1)
        } onBell: { appIsActive in
            onBell(appIsActive)
        }
        view.processDelegate = delegate
        views[id] = view
        delegates[id] = delegate

        let launch = ShellLaunch.program(
            executable: executable, arguments: arguments, extraEnvironment: environment,
            baseEnvironment: ExecutableLocator.environment, shell: ShellLaunch.loginShell())
        logger.info("Starting terminal session with \(launch.execName, privacy: .public)")
        view.startProcess(
            executable: launch.executable, args: launch.arguments, environment: launch.environment,
            execName: launch.execName, currentDirectory: directory.path)
        running.insert(id)
        sessions.insert(id)
    }

    /// Whether the session's process runs.
    public func isRunning(_ id: UUID) -> Bool {
        running.contains(id)
    }

    /// Ends the session's process (if it still runs) and releases its view.
    public func terminate(_ id: UUID) {
        running.remove(id)
        sessions.remove(id)
        delegates[id] = nil
        guard let view = views.removeValue(forKey: id) else { return }
        if view.process.running { view.terminate() }
        view.removeFromSuperview()
    }

    /// Sends text to the session's program as if typed (e.g. a path); ignored when it doesn't run.
    public func send(_ text: String, to id: UUID) {
        guard running.contains(id), let view = views[id] else { return }
        view.send(txt: text)
    }

    /// The session's terminal view, while it exists.
    func view(for id: UUID) -> LocalProcessTerminalView? {
        views[id]
    }

    /// Scrollback and keyboard for every session. Option types what the layout puts on the key (`~ @ [ ] { } |` on
    /// Swiss and German keyboards) — on the left too unless the user made it Meta
    /// (`TerminalPreferences.leftOptionIsMetaKey`). With arrows, Backspace and Enter it is Meta on both sides (word
    /// jumps, ⌥⏎). ⇧⏎ becomes a new line through SwiftTerm's kitty keyboard protocol once the program asks for it.
    static func configure(_ view: TerminalView, leftOptionIsMeta: Bool) {
        view.changeScrollback(ShellLaunch.scrollback)
        applyOption(leftOptionIsMeta: leftOptionIsMeta, to: view)
        view.installColors(
            TerminalPalette.ansi.map { color in
                let parts = TerminalPalette.components(color)
                return SwiftTerm.Color(red8: parts.red, green8: parts.green, blue8: parts.blue)
            })
    }

    static func applyOption(leftOptionIsMeta: Bool, to view: TerminalView) {
        view.optionAsMetaKey = leftOptionIsMeta
        view.optionAsMetaSide = .left
        view.optionAsMetaKeyForFunctionalKeys = true
    }
}

/// Forwards SwiftTerm callbacks (bell, process exit) to the store's closures.
/// SwiftTerm delivers them on the main queue or its parse thread and its protocol is not actor-annotated, hence
/// the hop.
private final class SessionDelegate: LocalProcessTerminalViewDelegate, Sendable {
    private let onExit: @MainActor (Int32?) -> Void
    private let onBell: @MainActor (Bool) -> Void

    init(onExit: @escaping @MainActor (Int32?) -> Void, onBell: @escaping @MainActor (Bool) -> Void) {
        self.onExit = onExit
        self.onBell = onBell
    }

    func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}

    func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}

    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}

    func bellRang(source: LocalProcessTerminalView, style: BellStyle) {
        let playsSound = style.playsSound
        Task { @MainActor [onBell] in
            if playsSound { NSSound.beep() }
            onBell(NSApp.isActive)
        }
    }

    func processTerminated(source: TerminalView, exitCode: Int32?) {
        Task { @MainActor [onExit] in onExit(exitCode) }
    }
}

@MainActor
enum TerminalFonts {
    /// Prefers an installed Nerd Font (prompt themes use its powerline glyphs), else the system monospaced font.
    static func preferred(size: CGFloat) -> NSFont {
        if let family = nerdFontFamily,
            let font = NSFontManager.shared.font(withFamily: family, traits: [], weight: 5, size: size)
        {
            return font
        }
        return NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
    }

    /// Looked up once: scanning all font families on every size change is slow.
    private static let nerdFontFamily: String? = {
        let families = NSFontManager.shared.availableFontFamilies.filter { $0.contains("Nerd Font Mono") }
        let preferred = ["JetBrainsMono", "MesloLG", "Hack", "FiraCode", "SauceCodePro", "CaskaydiaCove"]
        return preferred.lazy.compactMap { name in families.first { $0.hasPrefix(name) } }.first ?? families.first
    }()
}

import AppKit
import DesignSystem
@preconcurrency import SwiftTerm
import SwiftUI

/// Shows the terminal of session `id` from `store` (container: it reads the store). Before the session starts, or
/// after it was terminated, it shows a one-line placeholder instead.
public struct SessionTerminalView: View {
    private let store: TerminalViewStore
    private let id: UUID

    public init(store: TerminalViewStore, id: UUID) {
        self.store = store
        self.id = id
    }

    public var body: some View {
        if store.sessions.contains(id), let view = store.view(for: id) {
            TerminalHostView(view: view)
        } else {
            TerminalPlaceholderView()
        }
    }
}

/// The empty terminal area (pure).
struct TerminalPlaceholderView: View {
    @Environment(\.minaPalette) private var palette

    var body: some View {
        Text("The session's terminal appears here once it starts.")
            .font(.callout)
            .foregroundStyle(palette.term.opacity(0.7))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.deep)
    }
}

/// Hosts a session's long-lived terminal view and themes it with the palette. The terminal sits in a container of
/// its own that takes it only once the container is in a window: SwiftUI also builds hosts that are never shown or are
/// on their way out (the detail when the terminal moves to its own window, or back), and those must not take it.
private struct TerminalHostView: NSViewRepresentable {
    let view: LocalProcessTerminalView
    @Environment(\.minaPalette) private var palette
    @AppStorage(TerminalPreferences.fontSizeKey) private var fontSize = TerminalPreferences.defaultFontSize
    @AppStorage(TerminalPreferences.leftOptionIsMetaKey) private var leftOptionIsMeta = false

    func makeNSView(context: Context) -> TerminalContainer {
        TerminalContainer(terminal: view, fontSize: CGFloat(TerminalPreferences.fontSize(fontSize)))
    }

    func updateNSView(_ container: TerminalContainer, context: Context) {
        let size = CGFloat(TerminalPreferences.fontSize(fontSize))
        container.fontSize = size
        if view.superview == nil, container.window != nil { container.takeTerminal() }
        if view.font.pointSize != size { view.font = TerminalFonts.preferred(size: size) }
        if view.optionAsMetaKey != leftOptionIsMeta {
            TerminalViewStore.applyOption(leftOptionIsMeta: leftOptionIsMeta, to: view)
        }
        view.nativeBackgroundColor = NSColor(palette.deep)
        view.nativeForegroundColor = NSColor(palette.term)
        view.caretColor = NSColor(palette.primary)
        view.selectedTextBackgroundColor = NSColor(palette.primary.opacity(0.35))
    }

    /// The terminal outlives this representable (it belongs to the session); only the container goes.
    static func dismantleNSView(_ container: TerminalContainer, coordinator: ()) {}
}

/// The place a terminal is shown in. Takes the terminal when it arrives in a window.
final class TerminalContainer: NSView {
    let terminal: LocalProcessTerminalView
    var fontSize: CGFloat

    init(terminal: LocalProcessTerminalView, fontSize: CGFloat) {
        self.terminal = terminal
        self.fontSize = fontSize
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { takeTerminal() }
    }

    func takeTerminal() {
        guard terminal.superview !== self else { return }
        terminal.removeFromSuperview()
        terminal.frame = bounds
        terminal.autoresizingMask = [.width, .height]
        addSubview(terminal)
        let terminal = terminal
        let size = fontSize
        DispatchQueue.main.async {
            // SwiftTerm keeps drawing with the old cell metrics after the view is attached again,
            // so set the font once more when the view is in the window.
            terminal.font = TerminalFonts.preferred(size: size)
            terminal.needsDisplay = true
            terminal.window?.makeFirstResponder(terminal)
        }
    }
}

#Preview("Placeholder") {
    TerminalPlaceholderView()
        .frame(width: 480, height: 200)
        .minaTheme(.default)
}

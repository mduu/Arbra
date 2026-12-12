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

/// Hosts a session's long-lived terminal view and themes it with the palette.
private struct TerminalHostView: NSViewRepresentable {
    let view: LocalProcessTerminalView
    @Environment(\.minaPalette) private var palette
    @AppStorage(TerminalPreferences.fontSizeKey) private var fontSize = TerminalPreferences.defaultFontSize
    @AppStorage(TerminalPreferences.leftOptionIsMetaKey) private var leftOptionIsMeta = false

    func makeNSView(context: Context) -> LocalProcessTerminalView {
        let size = CGFloat(TerminalPreferences.fontSize(fontSize))
        DispatchQueue.main.async {
            // SwiftTerm keeps drawing with the old cell metrics after the view is attached again,
            // so set the font once more when the view is in the window.
            view.font = TerminalFonts.preferred(size: size)
            view.window?.makeFirstResponder(view)
        }
        return view
    }

    func updateNSView(_ nsView: LocalProcessTerminalView, context: Context) {
        let size = CGFloat(TerminalPreferences.fontSize(fontSize))
        if nsView.font.pointSize != size { nsView.font = TerminalFonts.preferred(size: size) }
        if nsView.optionAsMetaKey != leftOptionIsMeta {
            TerminalViewStore.applyOption(leftOptionIsMeta: leftOptionIsMeta, to: nsView)
        }
        nsView.nativeBackgroundColor = NSColor(palette.deep)
        nsView.nativeForegroundColor = NSColor(palette.term)
        nsView.caretColor = NSColor(palette.primary)
        nsView.selectedTextBackgroundColor = NSColor(palette.primary.opacity(0.35))
    }

    /// The view outlives this representable (it belongs to the session), so it is only detached.
    static func dismantleNSView(_ nsView: LocalProcessTerminalView, coordinator: ()) {}
}

#Preview("Placeholder") {
    TerminalPlaceholderView()
        .frame(width: 480, height: 200)
        .minaTheme(.default)
}

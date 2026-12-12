import AppKit
@preconcurrency import SwiftTerm
import Testing

@testable import FeatureSessions

@MainActor
struct TerminalContainerTests {
    /// Regression: a host SwiftUI builds but never shows must not take the terminal from the one on screen
    /// (the detached terminal window showed an empty terminal).
    @Test func onlyAContainerInAWindowTakesTheTerminal() {
        let terminal = LocalProcessTerminalView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
            defer: true)
        let shown = TerminalContainer(terminal: terminal, fontSize: 13)
        window.contentView?.addSubview(shown)
        #expect(terminal.superview === shown)
        let offscreen = TerminalContainer(terminal: terminal, fontSize: 13)
        #expect(terminal.superview === shown)
        let other = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
            defer: true)
        other.contentView?.addSubview(offscreen)
        #expect(terminal.superview === offscreen)
    }
}

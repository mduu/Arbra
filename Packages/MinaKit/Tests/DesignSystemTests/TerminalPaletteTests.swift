import SwiftUI
import Testing

@testable import DesignSystem

struct TerminalPaletteTests {
    /// Every ANSI colour but black reaches 4.5:1 on the terminal background of every theme and appearance.
    @Test func readableOnEveryTerminalBackground() throws {
        for theme in MinaTheme.allCases {
            for scheme in [ColorScheme.light, .dark] {
                let deep = try #require(RGB(hex: theme.hexValues(for: scheme).deep))
                for (index, color) in TerminalPalette.ansi.enumerated() where index != 0 {
                    let rgb = try #require(RGB(hex: String(format: "%06X", color)))
                    #expect(RGB.contrast(rgb, deep) >= 4.5, "ANSI \(index) on \(theme) \(scheme)")
                }
            }
        }
    }
}

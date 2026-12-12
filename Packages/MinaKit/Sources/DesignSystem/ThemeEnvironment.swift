import SwiftUI

extension EnvironmentValues {
    /// The active theme.
    @Entry public var minaTheme: MinaTheme = .default
    /// The active theme's palette, resolved for the current appearance.
    @Entry public var minaPalette: ThemePalette = MinaTheme.default.palette(for: .light)
}

extension View {
    /// Applies a theme: sets `minaTheme` and the palette for the current `colorScheme`.
    public func minaTheme(_ theme: MinaTheme) -> some View {
        modifier(MinaThemeModifier(theme: theme))
    }
}

private struct MinaThemeModifier: ViewModifier {
    let theme: MinaTheme
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .environment(\.minaTheme, theme)
            .environment(\.minaPalette, theme.palette(for: colorScheme))
    }
}

import SwiftUI

/// Swatches of every theme in both appearances, for previews and design checks.
struct ThemeSwatchesView: View {
    let theme: MinaTheme
    let colorScheme: ColorScheme

    private struct Swatch {
        let name: String
        let background: Color
        let foreground: Color
    }

    private var palette: ThemePalette { theme.palette(for: colorScheme) }

    var body: some View {
        let swatches: [Swatch] = [
            Swatch(name: "primary", background: palette.primary, foreground: palette.onPrimary),
            Swatch(name: "secondary", background: palette.secondary, foreground: palette.text),
            Swatch(name: "tint", background: palette.tint, foreground: palette.primary),
            Swatch(name: "accent", background: palette.accent, foreground: palette.onAccent),
            Swatch(name: "surface", background: palette.surface, foreground: palette.text),
            Swatch(name: "elevated", background: palette.elevated, foreground: palette.text),
            Swatch(name: "selected", background: palette.selected, foreground: palette.text),
            Swatch(name: "deep", background: palette.deep, foreground: palette.term),
            Swatch(name: "sidebar", background: palette.sidebar, foreground: palette.sbText),
            Swatch(name: "sbSel", background: palette.sbSel, foreground: palette.sbSelText),
            Swatch(name: "sbBadge", background: palette.sbBadge, foreground: palette.sbBadgeText),
        ]
        VStack(alignment: .leading, spacing: 6) {
            Text("\(theme.displayName) · \(colorScheme == .dark ? "Dark" : "Light")")
                .font(.headline)
                .foregroundStyle(palette.text)
            HStack(spacing: 4) {
                ForEach(swatches, id: \.name) { swatch in
                    Text(swatch.name)
                        .font(.caption2)
                        .foregroundStyle(swatch.foreground)
                        .frame(width: 64, height: 40)
                        .background(swatch.background, in: .rect(cornerRadius: 6))
                }
                Text("fill")
                    .font(.caption2)
                    .foregroundStyle(palette.buttonText)
                    .frame(width: 64, height: 40)
                    .background(palette.buttonFill, in: .rect(cornerRadius: 6))
            }
        }
        .padding(10)
        .background(palette.surface)
    }
}

#Preview("Themes") {
    VStack(alignment: .leading, spacing: 0) {
        ForEach(MinaTheme.allCases) { theme in
            ThemeSwatchesView(theme: theme, colorScheme: .light)
            ThemeSwatchesView(theme: theme, colorScheme: .dark)
        }
    }
}

import DesignSystem
import SwiftUI

extension View {
    /// The ground of every iOS page below the home: the theme's surface (the iOS app is dark only,
    /// `specs/ux_design.md` §7).
    func minaPage() -> some View {
        modifier(MinaPageModifier())
    }
}

private struct MinaPageModifier: ViewModifier {
    @Environment(\.minaPalette) private var palette

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(palette.surface.ignoresSafeArea())
    }
}

/// A section title in the iOS lists, coloured by what it means.
struct SectionTitle: View {
    let id: String
    let title: String
    @Environment(\.minaPalette) private var palette

    var body: some View {
        Text(title).font(.footnote.weight(.bold)).foregroundStyle(color)
    }

    private var color: Color {
        switch id {
        case "overdue": palette.critical
        case "due", "today": palette.primary
        default: palette.text2
        }
    }
}

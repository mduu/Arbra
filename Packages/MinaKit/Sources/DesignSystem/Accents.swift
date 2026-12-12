import SwiftUI

/// The AI accent gradient, the same in every theme and reserved for AI content (`specs/ux_design.md` §3.5).
public enum AIAccent {
    /// Gradient stops: violet, indigo, teal.
    public static let gradientHex = ["#B399F2", "#6E78F0", "#59C7C7"]
    /// Opacity of the border.
    public static let outlineOpacity = 0.75
    /// Opacity of the background tint at its start and end.
    public static let cardTint = (start: 0.16, end: 0.06)
    /// Corner radius of the border.
    public static let cornerRadius: CGFloat = 12

    static var colors: [Color] { gradientHex.map { Color(hexOrClear: $0) } }

    /// The gradient colours with the background tint fading linearly from `cardTint.start` to `cardTint.end`.
    static var backgroundStops: [Gradient.Stop] {
        let last = Double(max(colors.count - 1, 1))
        return colors.enumerated().map { index, color in
            let location = Double(index) / last
            let opacity = cardTint.start + (cardTint.end - cardTint.start) * location
            return Gradient.Stop(color: color.opacity(opacity), location: location)
        }
    }
}

/// The user accent: a two-colour gradient from the theme's `uaA` to `uaB` (`specs/ux_design.md` §3.5).
public enum UserAccent {
    /// Opacity of the border.
    public static let outlineOpacity = 0.75
    /// Corner radius of the border.
    public static let cornerRadius: CGFloat = 10
}

extension View {
    /// Marks AI-produced content: a 1 pt gradient border and a faint gradient background.
    public func aiAccent() -> some View {
        modifier(AIAccentModifier())
    }

    /// Marks what the user writes: a 1 pt border in the theme's user accent gradient.
    public func userAccent() -> some View {
        modifier(UserAccentModifier())
    }
}

private struct AIAccentModifier: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: AIAccent.cornerRadius, style: .continuous)
        let colors = AIAccent.colors
        content
            .background {
                shape.fill(
                    LinearGradient(stops: AIAccent.backgroundStops, startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1
                )
                .opacity(AIAccent.outlineOpacity)
            }
    }
}

private struct UserAccentModifier: ViewModifier {
    @Environment(\.minaPalette) private var palette

    func body(content: Content) -> some View {
        content
            .overlay {
                RoundedRectangle(cornerRadius: UserAccent.cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [palette.uaA, palette.uaB], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1
                    )
                    .opacity(UserAccent.outlineOpacity)
            }
    }
}

#Preview("AI accent") {
    Text("Summary written by an agent.")
        .padding()
        .aiAccent()
        .padding()
        .minaTheme(.default)
}

#Preview("User accent") {
    ForEach(MinaTheme.allCases) { theme in
        Text("A note by the user (\(theme.displayName)).")
            .padding()
            .userAccent()
            .minaTheme(theme)
    }
    .padding()
}

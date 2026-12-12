import DesignSystem
import SwiftUI

/// Concentric rings of what is left (pure): outermost first. Plenty left shows the AI gradient, 20 % or less the
/// warning colour, under 10 % the critical colour; an unknown value (`nil`) shows only the empty track.
public struct UsageRingsView: View {
    let remaining: [Double?]
    var lineWidth: CGFloat = 3
    var gap: CGFloat = 1.5
    @Environment(\.minaPalette) private var palette

    public init(remaining: [Double?], lineWidth: CGFloat = 3, gap: CGFloat = 1.5) {
        self.remaining = remaining
        self.lineWidth = lineWidth
        self.gap = gap
    }

    public var body: some View {
        ZStack {
            ForEach(Array(remaining.enumerated()), id: \.offset) { index, value in
                let inset = CGFloat(index) * (lineWidth + gap) + lineWidth / 2
                Circle()
                    .inset(by: inset)
                    .stroke(palette.primary.opacity(0.16), lineWidth: lineWidth)
                if let value {
                    Circle()
                        .inset(by: inset)
                        .trim(from: 0, to: max(value, 0.005))
                        .stroke(
                            Self.style(for: value, palette: palette),
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                }
            }
        }
        .animation(.snappy, value: remaining)
    }

    static func style(for remaining: Double, palette: ThemePalette) -> AnyShapeStyle {
        switch ClaudeUsage.Level(remaining: remaining) {
        case .plenty:
            AnyShapeStyle(LinearGradient(colors: aiColors, startPoint: .topLeading, endPoint: .bottomTrailing))
        case .low: AnyShapeStyle(palette.warning)
        case .critical: AnyShapeStyle(palette.critical)
        }
    }

    /// Text and bar colour for a share left.
    static func color(for remaining: Double, palette: ThemePalette) -> Color {
        switch ClaudeUsage.Level(remaining: remaining) {
        case .plenty: palette.primary
        case .low: palette.warning
        case .critical: palette.critical
        }
    }

    /// The AI accent's gradient stops (`AIAccent.gradientHex`) as colours.
    static let aiColors: [Color] = AIAccent.gradientHex.compactMap { hex in
        guard let value = UInt32(hex.dropFirst(), radix: 16) else { return nil }
        return Color(
            .sRGB, red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255)
    }
}

#Preview {
    HStack(spacing: 20) {
        UsageRingsView(remaining: [0.82, 0.59, 0.76]).frame(width: 22, height: 22)
        UsageRingsView(remaining: [0.74, 0.17, 0.55], lineWidth: 6, gap: 3).frame(width: 64, height: 64)
        UsageRingsView(remaining: [0.41, 0.06, nil], lineWidth: 6, gap: 3).frame(width: 64, height: 64)
    }
    .padding()
    .minaTheme(.default)
}

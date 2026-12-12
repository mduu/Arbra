import DesignSystem
import SwiftUI

/// The theme look of the update UI.
enum UpdateBrand {
    static func gradient(_ palette: ThemePalette) -> LinearGradient {
        LinearGradient(
            colors: [palette.primary, palette.secondary, palette.accent], startPoint: .leading, endPoint: .trailing)
    }

    static func border(_ palette: ThemePalette) -> LinearGradient {
        LinearGradient(
            colors: [palette.primary.opacity(0.55), palette.accent.opacity(0.35), palette.line.opacity(0)],
            startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// Material with a soft theme glow from the top corner.
struct UpdateCardBackground: View {
    @Environment(\.minaPalette) private var palette

    var body: some View {
        ZStack {
            Rectangle().fill(.regularMaterial)
            palette.elevated.opacity(0.6)
            RadialGradient(
                colors: [palette.tint, palette.tint.opacity(0)],
                center: .topLeading, startRadius: 0, endRadius: 260)
            RadialGradient(
                colors: [palette.accent.opacity(0.12), palette.accent.opacity(0)],
                center: .topTrailing, startRadius: 0, endRadius: 180)
        }
    }
}

/// The app icon on a glowing ring that turns while work is going on (still with Reduce Motion).
struct UpdateIconHalo: View {
    let icon: Image
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.minaPalette) private var palette

    var body: some View {
        ZStack {
            Circle()
                .fill(palette.tint)
                .blur(radius: 10)
            if isActive && !reduceMotion {
                TimelineView(.animation) { context in
                    ring.rotationEffect(.degrees(context.date.timeIntervalSinceReferenceDate * 120))
                }
            } else {
                ring
            }
            icon
                .resizable()
                .interpolation(.high)
                .frame(width: 44, height: 44)
        }
        .frame(width: 56, height: 56)
        .accessibilityHidden(true)
    }

    private var ring: some View {
        Circle()
            .strokeBorder(
                AngularGradient(
                    colors: [palette.primary, palette.accent, palette.secondary, palette.primary], center: .center),
                lineWidth: 2
            )
            .opacity(isActive ? 1 : 0.6)
    }
}

/// A slim theme gradient bar: determinate with `fraction`, otherwise a sweeping highlight.
struct UpdateProgressBar: View {
    let fraction: Double?
    let label: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.minaPalette) private var palette

    var body: some View {
        HStack(spacing: 10) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.tint)
                    if let fraction {
                        Capsule()
                            .fill(UpdateBrand.gradient(palette))
                            .frame(width: max(6, proxy.size.width * fraction))
                            .animation(.easeOut(duration: 0.25), value: fraction)
                    } else if reduceMotion {
                        Capsule().fill(UpdateBrand.gradient(palette)).opacity(0.6)
                    } else {
                        sweep(width: proxy.size.width)
                    }
                }
                .clipShape(Capsule())
            }
            .frame(height: 6)
            if let label {
                Text(label)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(palette.text2)
                    .frame(minWidth: 36, alignment: .trailing)
            }
        }
        .frame(height: 22)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue(label ?? String(localized: "In progress"))
    }

    private func sweep(width: CGFloat) -> some View {
        TimelineView(.animation) { context in
            let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.4) / 1.4
            Capsule()
                .fill(UpdateBrand.gradient(palette))
                .frame(width: width * 0.35)
                .offset(x: (width * 1.35) * phase - width * 0.35)
        }
    }
}

/// The lines of a release's change list (plain Markdown as `scripts/publish.sh` writes it).
enum ReleaseNotes {
    enum Line: Hashable {
        case heading(String)
        case bullet(String)
        case paragraph(String)
    }

    static func lines(of text: String) -> [Line] {
        text.components(separatedBy: .newlines).compactMap { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { return nil }
            if line.hasPrefix("#") {
                return .heading(String(line.drop { $0 == "#" }).trimmingCharacters(in: .whitespaces))
            }
            if line.hasPrefix("- ") || line.hasPrefix("* ") { return .bullet(String(line.dropFirst(2))) }
            return .paragraph(line)
        }
    }
}

/// A release's change list: bullets, headings and paragraphs with inline Markdown (bold, italics, code, links).
struct ReleaseNotesView: View {
    let text: String
    @Environment(\.minaPalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(ReleaseNotes.lines(of: text).enumerated()), id: \.offset) { _, line in
                switch line {
                case .heading(let text):
                    Text(Self.inline(text)).font(.callout.weight(.semibold)).foregroundStyle(palette.text)
                case .bullet(let text):
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("•").foregroundStyle(palette.primary)
                        Text(Self.inline(text)).foregroundStyle(palette.text)
                    }
                case .paragraph(let text):
                    Text(Self.inline(text)).foregroundStyle(palette.text)
                }
            }
        }
    }

    private static func inline(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}

#Preview("Release notes") {
    ReleaseNotesView(text: "## Highlights\n- **Self-update** from GitHub\n- Faster `mina` command\nThanks!")
        .padding()
        .minaTheme(.default)
}

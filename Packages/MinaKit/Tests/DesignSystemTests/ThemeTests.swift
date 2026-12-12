import SwiftUI
import Testing

@testable import DesignSystem

private struct ContrastPair {
    let name: String
    let foreground: String
    let background: String
}

private let schemes: [ColorScheme] = [.light, .dark]

private func allHex(_ values: ThemeHexValues) -> [String: String] {
    Dictionary(
        uniqueKeysWithValues: Mirror(reflecting: values).children.compactMap { child in
            (child.value as? String).map { (child.label ?? "", $0) }
        })
}

private func contrast(_ first: String, _ second: String) throws -> Double {
    RGB.contrast(try #require(RGB(hex: first)), try #require(RGB(hex: second)))
}

@Test func themeRawValuesMatchMinaMdKey() {
    #expect(MinaTheme.allCases.map(\.rawValue) == ["terracotta", "amber", "gold"])
    #expect(MinaTheme.default == .terracotta)
}

@Test(arguments: MinaTheme.allCases, schemes)
func everyTokenIsAValidHexColour(theme: MinaTheme, scheme: ColorScheme) {
    let values = allHex(theme.hexValues(for: scheme))
    #expect(values.count == 26)
    for (token, hex) in values {
        #expect(RGB(hex: hex) != nil, "\(theme) \(scheme) \(token): \(hex)")
    }
}

@Test func lightAndDarkDiffer() {
    for theme in MinaTheme.allCases {
        #expect(theme.hexValues(for: .light) != theme.hexValues(for: .dark))
    }
}

@Test func onlyGoldHasAFill() throws {
    #expect(MinaTheme.terracotta.fill == nil)
    #expect(MinaTheme.amber.fill == nil)
    let fill = try #require(MinaTheme.gold.fill)
    #expect(fill.gradientHex == ["#B8862B", "#F7DC86", "#D9A441"])
    #expect(fill.textHex == "#1A1203")
    #expect(MinaTheme.gold.palette(for: .dark).fillText != nil)
    #expect(MinaTheme.amber.palette(for: .dark).fill == nil)
}

@Test func hexParsing() throws {
    let rgb = try #require(RGB(hex: "#FF8000"))
    #expect(rgb.red == 1)
    #expect(abs(rgb.green - 128.0 / 255) < 1e-9)
    #expect(rgb.blue == 0)
    #expect(RGB(hex: "a63e1c") != nil)
    #expect(RGB(hex: "#FFF") == nil)
    #expect(RGB(hex: "#GG0000") == nil)
    #expect(RGB(hex: "#+12345") == nil)
    #expect(RGB(hex: "") == nil)
    #expect(Color(hex: "#12345") == nil)
}

@Test func contrastOfBlackOnWhiteIs21() throws {
    #expect(abs(try contrast("#000000", "#FFFFFF") - 21) < 1e-9)
}

@Test func statusColours() {
    #expect(StatusColor.warning.hex(for: .light) == "#E8891C")
    #expect(StatusColor.warning.hex(for: .dark) == "#F5A23D")
    #expect(StatusColor.critical.hex(for: .light) == "#D93A3A")
    #expect(StatusColor.critical.hex(for: .dark) == "#F06262")
}

@Test(arguments: MinaTheme.allCases, schemes)
func textReachesWCAGContrast(theme: MinaTheme, scheme: ColorScheme) throws {
    let hex = theme.hexValues(for: scheme)
    let pairs: [ContrastPair] = [
        ContrastPair(name: "text/surface", foreground: hex.text, background: hex.surface),
        ContrastPair(name: "text/elevated", foreground: hex.text, background: hex.elevated),
        ContrastPair(name: "text/selected", foreground: hex.text, background: hex.selected),
        ContrastPair(name: "text2/surface", foreground: hex.text2, background: hex.surface),
        ContrastPair(name: "text2/elevated", foreground: hex.text2, background: hex.elevated),
        ContrastPair(name: "primary/tint", foreground: hex.primary, background: hex.tint),
        ContrastPair(name: "onPrimary/primary", foreground: hex.onPrimary, background: hex.primary),
        ContrastPair(name: "onAccent/accent", foreground: hex.onAccent, background: hex.accent),
        ContrastPair(name: "term/deep", foreground: hex.term, background: hex.deep),
        ContrastPair(name: "sbText/sidebar", foreground: hex.sbText, background: hex.sidebar),
        ContrastPair(name: "sbText2/sidebar", foreground: hex.sbText2, background: hex.sidebar),
        ContrastPair(name: "sbSelText/sbSel", foreground: hex.sbSelText, background: hex.sbSel),
        ContrastPair(name: "sbBadgeText/sbBadge", foreground: hex.sbBadgeText, background: hex.sbBadge),
    ]
    for pair in pairs {
        let ratio = try contrast(pair.foreground, pair.background)
        #expect(ratio >= 4.5, "\(theme) \(scheme) \(pair.name): \(ratio)")
    }
}

@Test func goldFillTextReachesWCAGContrast() throws {
    let fill = try #require(MinaTheme.gold.fill)
    #expect(try contrast(fill.textHex, fill.gradientHex[0]) >= 4.5)
}

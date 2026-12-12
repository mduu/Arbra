import SwiftUI

/// The raw hex strings (`#RRGGBB`) of every token of one theme in one appearance, as in `specs/design/themes.json`.
public struct ThemeHexValues: Sendable, Equatable {
    /// Key actions, active states, primary text accents.
    public let primary: String
    /// Secondary marks (list dots, charts).
    public let secondary: String
    /// Light chips and hover backgrounds.
    public let tint: String
    /// The one precious accent: "needs you" in the content area.
    public let accent: String
    /// Text on primary.
    public let onPrimary: String
    /// Text on accent.
    public let onAccent: String
    /// Content background (list).
    public let surface: String
    /// Detail pane and cards.
    public let elevated: String
    /// Selected row in the content area.
    public let selected: String
    /// Separators and borders.
    public let line: String
    /// Body text.
    public let text: String
    /// Secondary text.
    public let text2: String
    /// Terminal and deepest background.
    public let deep: String
    /// Terminal text.
    public let term: String
    /// Sidebar background.
    public let sidebar: String
    /// Sidebar text.
    public let sbText: String
    /// Sidebar secondary text.
    public let sbText2: String
    /// Selected sidebar row.
    public let sbSel: String
    /// Text on selected sidebar row.
    public let sbSelText: String
    /// Sidebar border.
    public let sbLine: String
    /// Sidebar list dot 1.
    public let sbDot1: String
    /// Sidebar list dot 2.
    public let sbDot2: String
    /// Sidebar badge background.
    public let sbBadge: String
    /// Sidebar badge text.
    public let sbBadgeText: String
    /// User accent gradient start.
    public let uaA: String
    /// User accent gradient end.
    public let uaB: String
}

/// Every token of one theme in one appearance as a SwiftUI `Color`, plus the raw hex strings.
public struct ThemePalette: Sendable {
    /// The hex strings the colours are made from.
    public let hex: ThemeHexValues
    /// The appearance this palette is for.
    public let colorScheme: ColorScheme
    /// The optional metallic fill (Gold only).
    public let themeFill: ThemeFill?
    /// Warning status colour, shared by all themes.
    public let warning: Color
    /// Critical status colour, shared by all themes.
    public let critical: Color
    /// Key actions, active states, primary text accents.
    public let primary: Color
    /// Secondary marks (list dots, charts).
    public let secondary: Color
    /// Light chips and hover backgrounds.
    public let tint: Color
    /// The one precious accent: "needs you" in the content area.
    public let accent: Color
    /// Text on primary.
    public let onPrimary: Color
    /// Text on accent.
    public let onAccent: Color
    /// Content background (list).
    public let surface: Color
    /// Detail pane and cards.
    public let elevated: Color
    /// Selected row in the content area.
    public let selected: Color
    /// Separators and borders.
    public let line: Color
    /// Body text.
    public let text: Color
    /// Secondary text.
    public let text2: Color
    /// Terminal and deepest background.
    public let deep: Color
    /// Terminal text.
    public let term: Color
    /// Sidebar background.
    public let sidebar: Color
    /// Sidebar text.
    public let sbText: Color
    /// Sidebar secondary text.
    public let sbText2: Color
    /// Selected sidebar row.
    public let sbSel: Color
    /// Text on selected sidebar row.
    public let sbSelText: Color
    /// Sidebar border.
    public let sbLine: Color
    /// Sidebar list dot 1.
    public let sbDot1: Color
    /// Sidebar list dot 2.
    public let sbDot2: Color
    /// Sidebar badge background.
    public let sbBadge: Color
    /// Sidebar badge text.
    public let sbBadgeText: Color
    /// User accent gradient start.
    public let uaA: Color
    /// User accent gradient end.
    public let uaB: Color

    /// Makes the colours from hex strings; an unparsable value becomes `.clear` (tests guard against that).
    public init(hex: ThemeHexValues, colorScheme: ColorScheme, fill: ThemeFill? = nil) {
        self.hex = hex
        self.colorScheme = colorScheme
        self.themeFill = fill
        warning = Color(hexOrClear: StatusColor.warning.hex(for: colorScheme))
        critical = Color(hexOrClear: StatusColor.critical.hex(for: colorScheme))
        primary = Color(hexOrClear: hex.primary)
        secondary = Color(hexOrClear: hex.secondary)
        tint = Color(hexOrClear: hex.tint)
        accent = Color(hexOrClear: hex.accent)
        onPrimary = Color(hexOrClear: hex.onPrimary)
        onAccent = Color(hexOrClear: hex.onAccent)
        surface = Color(hexOrClear: hex.surface)
        elevated = Color(hexOrClear: hex.elevated)
        selected = Color(hexOrClear: hex.selected)
        line = Color(hexOrClear: hex.line)
        text = Color(hexOrClear: hex.text)
        text2 = Color(hexOrClear: hex.text2)
        deep = Color(hexOrClear: hex.deep)
        term = Color(hexOrClear: hex.term)
        sidebar = Color(hexOrClear: hex.sidebar)
        sbText = Color(hexOrClear: hex.sbText)
        sbText2 = Color(hexOrClear: hex.sbText2)
        sbSel = Color(hexOrClear: hex.sbSel)
        sbSelText = Color(hexOrClear: hex.sbSelText)
        sbLine = Color(hexOrClear: hex.sbLine)
        sbDot1 = Color(hexOrClear: hex.sbDot1)
        sbDot2 = Color(hexOrClear: hex.sbDot2)
        sbBadge = Color(hexOrClear: hex.sbBadge)
        sbBadgeText = Color(hexOrClear: hex.sbBadgeText)
        uaA = Color(hexOrClear: hex.uaA)
        uaB = Color(hexOrClear: hex.uaB)
    }
}

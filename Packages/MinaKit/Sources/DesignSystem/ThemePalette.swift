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
    // One colour per token; the roles are documented on `ThemeHexValues`.
    public let primary: Color
    public let secondary: Color
    public let tint: Color
    public let accent: Color
    public let onPrimary: Color
    public let onAccent: Color
    public let surface: Color
    public let elevated: Color
    public let selected: Color
    public let line: Color
    public let text: Color
    public let text2: Color
    public let deep: Color
    public let term: Color
    public let sidebar: Color
    public let sbText: Color
    public let sbText2: Color
    public let sbSel: Color
    public let sbSelText: Color
    public let sbLine: Color
    public let sbDot1: Color
    public let sbDot2: Color
    public let sbBadge: Color
    public let sbBadgeText: Color
    public let uaA: Color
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

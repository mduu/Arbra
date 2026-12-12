import SwiftUI

/// An sRGB colour with components in 0…1, parsed from `#RRGGBB`.
struct RGB: Equatable {
    var red: Double
    var green: Double
    var blue: Double

    /// Parses `#RRGGBB` or `RRGGBB`; returns `nil` for anything else.
    init?(hex: String) {
        let digits = hex.hasPrefix("#") ? hex.dropFirst() : Substring(hex)
        guard digits.count == 6, digits.allSatisfy(\.isHexDigit), let value = UInt32(digits, radix: 16) else {
            return nil
        }
        red = Double((value >> 16) & 0xFF) / 255
        green = Double((value >> 8) & 0xFF) / 255
        blue = Double(value & 0xFF) / 255
    }

    /// WCAG 2 relative luminance.
    var relativeLuminance: Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.040_45 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// WCAG 2 contrast ratio between two colours (1…21).
    static func contrast(_ first: RGB, _ second: RGB) -> Double {
        let lighter = max(first.relativeLuminance, second.relativeLuminance)
        let darker = min(first.relativeLuminance, second.relativeLuminance)
        return (lighter + 0.05) / (darker + 0.05)
    }
}

extension Color {
    /// A colour from `#RRGGBB`, or `nil` if the string does not parse.
    init?(hex: String) {
        guard let rgb = RGB(hex: hex) else { return nil }
        self.init(.sRGB, red: rgb.red, green: rgb.green, blue: rgb.blue, opacity: 1)
    }

    /// A colour from `#RRGGBB`, or `.clear` if the string does not parse.
    init(hexOrClear hex: String) {
        self = Color(hex: hex) ?? .clear
    }
}

extension Color {
    /// A colour from `#RRGGBB`, grey if it cannot be read (calendar colours from the system).
    public init(hexString: String) {
        guard let rgb = RGB(hex: hexString) else {
            self = .gray
            return
        }
        self.init(.sRGB, red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}

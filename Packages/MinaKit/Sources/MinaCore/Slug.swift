import Foundation

/// File and folder names made from titles (`specs/file_formats.md` §1): set once, never renamed.
public enum Slug {
    /// Lowercase ASCII words joined by `-`, at most `maxLength` characters; `untitled` if nothing is left.
    public static func make(_ title: String, maxLength: Int = 48) -> String {
        let folded = title.folding(
            options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en")
        )
        .replacingOccurrences(of: "ß", with: "ss")
        var words: [String] = []
        var current = ""
        for scalar in folded.unicodeScalars {
            if scalar.isASCII, CharacterSet.alphanumerics.contains(scalar) {
                current.unicodeScalars.append(scalar)
            } else if !current.isEmpty {
                words.append(current)
                current = ""
            }
        }
        if !current.isEmpty { words.append(current) }
        var slug = ""
        for word in words {
            let next = slug.isEmpty ? word : slug + "-" + word
            if next.count > maxLength { break }
            slug = next
        }
        if slug.isEmpty, let first = words.first { slug = String(first.prefix(maxLength)) }
        return slug.isEmpty ? "untitled" : slug.lowercased()
    }

    /// The file name of a task: `<slug>-<id>.md`.
    public static func fileName(title: String, id: ItemID) -> String {
        "\(make(title))-\(id.rawValue).md"
    }
}

/// A stable identifier of a task, list, group, context, topic, automation or host.
///
/// Eight lowercase characters of Crockford base32 (for example `7k3m9pqa`), as in `specs/file_formats.md` §1.
/// IDs never change: links between files use them, never titles or paths.
public struct ItemID: Hashable, Sendable, Comparable, CustomStringConvertible {
    /// The Crockford base32 alphabet in lowercase: digits and letters without `i`, `l`, `o` and `u`.
    public static let alphabet = Array("0123456789abcdefghjkmnpqrstvwxyz")

    /// Number of characters of an ID.
    public static let length = 8

    /// The ID's text, always valid and lowercase.
    public let rawValue: String

    /// Validates an ID read from a file. Accepts upper case and returns it lowercased; rejects anything else.
    public init?(_ text: String) {
        let lowered = text.lowercased()
        guard lowered.count == Self.length, lowered.allSatisfy({ Self.alphabet.contains($0) }) else { return nil }
        rawValue = lowered
    }

    /// Creates a new random ID.
    public static func random() -> ItemID {
        var generator = SystemRandomNumberGenerator()
        return random(using: &generator)
    }

    /// Creates a new random ID from the given generator (deterministic in tests).
    public static func random<G: RandomNumberGenerator>(using generator: inout G) -> ItemID {
        let text = String((0..<length).map { _ in alphabet.randomElement(using: &generator) ?? "0" })
        return ItemID(unchecked: text)
    }

    private init(unchecked text: String) {
        rawValue = text
    }

    public var description: String { rawValue }

    public static func < (lhs: ItemID, rhs: ItemID) -> Bool { lhs.rawValue < rhs.rawValue }
}

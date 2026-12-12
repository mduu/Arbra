import Foundation

/// Reads a GitHub repository reference as the user types or pastes it.
public enum GitHubRepository {
    /// `owner/repo` from `owner/repo`, `https://github.com/owner/repo(.git)`, `github.com/owner/repo` or
    /// `git@github.com:owner/repo.git`; nil for anything else.
    public static func parse(_ text: String) -> String? {
        var rest = text.trimmingCharacters(in: .whitespacesAndNewlines)
        var isURL = false
        for prefix in ["https://", "http://", "ssh://git@", "git@"] where rest.lowercased().hasPrefix(prefix) {
            rest = String(rest.dropFirst(prefix.count))
            isURL = true
            break
        }
        let lowered = rest.lowercased()
        if lowered.hasPrefix("www.github.com") { rest = String(rest.dropFirst("www.".count)) }
        if rest.lowercased().hasPrefix("github.com") {
            rest = String(rest.dropFirst("github.com".count))
            guard let separator = rest.first, separator == "/" || separator == ":" else { return nil }
            rest = String(rest.dropFirst())
            isURL = true
        } else if isURL {
            return nil
        }
        var parts = rest.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        if isURL {
            // A URL may point into the repository (`/tree/main`, a trailing slash); only owner and name count.
            parts = Array(parts.prefix(2))
        }
        guard parts.count == 2 else { return nil }
        let owner = parts[0]
        var name = parts[1]
        if let query = name.firstIndex(where: { $0 == "?" || $0 == "#" }) { name = String(name[..<query]) }
        if name.lowercased().hasSuffix(".git") { name = String(name.dropLast(4)) }
        guard isValidOwner(owner), isValidName(name) else { return nil }
        return "\(owner)/\(name)"
    }

    private static func isValidOwner(_ owner: String) -> Bool {
        !owner.isEmpty && owner.count <= 39 && !owner.hasPrefix("-")
            && owner.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
    }

    private static func isValidName(_ name: String) -> Bool {
        !name.isEmpty && name != "." && name != ".."
            && name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "-_.".contains($0)) }
    }
}

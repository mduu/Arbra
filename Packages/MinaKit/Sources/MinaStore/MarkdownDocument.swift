import Foundation
import Yams

/// A Markdown file with YAML frontmatter (`specs/file_formats.md` §1).
///
/// Round-trip safe: unknown keys and their order are kept, the body is never touched unless set.
/// The frontmatter is written in one canonical form (comments inside it are not kept).
public struct MarkdownDocument: Equatable {
    /// The frontmatter as an ordered mapping.
    public var frontmatter: Node.Mapping
    /// Everything after the closing `---`, exactly as read.
    public var body: String

    public init(frontmatter: Node.Mapping = Node.Mapping([]), body: String = "") {
        self.frontmatter = frontmatter
        self.body = body
    }

    public enum ParseError: Error, Equatable {
        case invalidFrontmatter(String)
    }

    /// Parses a file's text. A file without frontmatter has an empty mapping and its whole text as body.
    public init(parsing text: String) throws {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        guard normalized.hasPrefix("---\n") || normalized == "---" else {
            self.init(body: normalized)
            return
        }
        let afterOpening = normalized.dropFirst(4)
        let closing: Range<String.Index>?
        if afterOpening.hasPrefix("---\n") || afterOpening == "---" {
            closing = afterOpening.startIndex..<afterOpening.index(afterOpening.startIndex, offsetBy: 3)
        } else {
            closing =
                afterOpening.range(of: "\n---\n")
                ?? afterOpening.range(of: "\n---", options: .anchored.union(.backwards))
        }
        guard let closing else { throw ParseError.invalidFrontmatter("missing closing ---") }
        let yaml = String(afterOpening[afterOpening.startIndex..<closing.lowerBound])
        var rest = afterOpening[closing.upperBound...]
        if rest.hasPrefix("\n") { rest = rest.dropFirst() }
        let mapping: Node.Mapping
        do {
            if yaml.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                mapping = Node.Mapping([])
            } else if let node = try Yams.compose(yaml: yaml), let parsed = node.mapping {
                mapping = parsed
            } else {
                throw ParseError.invalidFrontmatter("frontmatter is not a mapping")
            }
        } catch let error as ParseError {
            throw error
        } catch {
            throw ParseError.invalidFrontmatter(String(describing: error))
        }
        self.init(frontmatter: mapping, body: String(rest))
    }

    /// The file's text: `---`, the frontmatter, `---`, then the body.
    public func serialized() throws -> String {
        var yaml = ""
        if !frontmatter.isEmpty {
            yaml = try Yams.serialize(node: Self.canonical(.mapping(frontmatter)), width: -1, allowUnicode: true)
        }
        return "---\n" + yaml + "---\n" + body
    }

    /// The canonical form: lists of plain values in flow style (`[a, b]`), as in the format examples.
    private static func canonical(_ node: Node) -> Node {
        switch node {
        case .mapping(let mapping):
            return .mapping(Node.Mapping(mapping.map { ($0.key, canonical($0.value)) }, mapping.tag, mapping.style))
        case .sequence(let sequence):
            let items = sequence.map(canonical)
            let allScalars = items.allSatisfy { $0.scalar != nil }
            return .sequence(Node.Sequence(items, sequence.tag, allScalars ? .flow : .block))
        default:
            return node
        }
    }

    // MARK: Typed access

    public func string(_ key: String) -> String? {
        frontmatter[key]?.string
    }

    public func bool(_ key: String) -> Bool? {
        frontmatter[key]?.bool
    }

    public func int(_ key: String) -> Int? {
        frontmatter[key]?.int
    }

    public func strings(_ key: String) -> [String] {
        frontmatter[key]?.sequence?.compactMap(\.string) ?? []
    }

    /// Sets a text value, quoted when it would otherwise read as another type (`'true'`, `'09:00'`);
    /// nil removes the key. An existing key keeps its position.
    public mutating func set(_ key: String, _ value: String?) {
        frontmatter[key] = value.map { Node.scalar($0.represented()) }
    }

    /// Sets a value written without quotes, such as a date (`2026-12-18`) that tools read as a date.
    public mutating func set(_ key: String, plain value: String?) {
        frontmatter[key] = value.map { Node($0, .implicit) }
    }

    public mutating func set(_ key: String, bool value: Bool?) {
        frontmatter[key] = value.map { Node($0 ? "true" : "false", .implicit) }
    }

    public mutating func set(_ key: String, int value: Int?) {
        frontmatter[key] = value.map { Node(String($0), .implicit) }
    }

    /// Sets a flow sequence of texts (`[a, b]`); an empty list removes the key.
    public mutating func set(_ key: String, strings values: [String]) {
        guard !values.isEmpty else {
            frontmatter[key] = nil
            return
        }
        frontmatter[key] = Node.sequence(Node.Sequence(values.map { Node.scalar($0.represented()) }, .implicit, .flow))
    }
}

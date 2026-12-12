import Foundation

/// Open-source software bundled with Mina, with the notice its license asks every copy to include.
/// A new bundled dependency gets an entry in `all` (shown in *About Mina*).
public struct Acknowledgement: Identifiable, Sendable {
    public let name: String
    public let purpose: String
    public let url: URL?
    public let license: String
    /// The license text, reflowed into paragraphs.
    public let notice: String

    public var id: String { name }

    public init(name: String, purpose: String, url: URL?, license: String, notice: String) {
        self.name = name
        self.purpose = purpose
        self.url = url
        self.license = license
        self.notice = Self.reflowed(notice)
    }

    public static let all = [swiftTerm, mcpSwiftSDK, yams]

    /// Terminal emulator of the session terminal (`FeatureSessions`).
    public static let swiftTerm = Acknowledgement(
        name: "SwiftTerm",
        purpose: String(localized: "Terminal emulator for session terminals"),
        url: URL(string: "https://github.com/migueldeicaza/SwiftTerm"),
        license: "MIT License",
        notice: swiftTermNotice)

    /// The MCP server of the app, the helper and `mina mcp` (`AgentAccess`).
    public static let mcpSwiftSDK = Acknowledgement(
        name: "MCP Swift SDK",
        purpose: String(localized: "MCP server for agents and the mina command"),
        url: URL(string: "https://github.com/modelcontextprotocol/swift-sdk"),
        license: "Apache License 2.0",
        notice: mcpNotice)

    /// YAML frontmatter of the Markdown files (`MinaStore`).
    public static let yams = Acknowledgement(
        name: "Yams",
        purpose: String(localized: "YAML frontmatter of tasks, lists and knowledge"),
        url: URL(string: "https://github.com/jpsim/Yams"),
        license: "MIT License",
        notice: yamsNotice)

    /// Joins hard-wrapped lines into paragraphs so the text wraps to the window; blank lines and lines starting
    /// with "Copyright" begin a new line.
    static func reflowed(_ text: String) -> String {
        var result: [String] = []
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty {
                if result.last?.isEmpty == false { result.append("") }
            } else if let last = result.last, !last.isEmpty, !line.hasPrefix("Copyright") {
                result[result.count - 1] = last + " " + line
            } else {
                result.append(line)
            }
        }
        return result.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

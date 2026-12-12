import Foundation

/// What the app tells the helper (`Application Support/Mina/helper.json`): the data root the app uses and extra
/// arguments for `claude`. Written only when the app runs on its normal data root, so a development instance with
/// `--data-root` never points the helper elsewhere.
public struct HelperConfiguration: Codable, Equatable, Sendable {
    public var dataRoot: String
    public var claudeArguments: [String]

    public init(dataRoot: String, claudeArguments: [String] = []) {
        self.dataRoot = dataRoot
        self.claudeArguments = claudeArguments
    }

    public static var file: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appending(
            path: "Mina/helper.json")
    }

    public static func load(from file: URL = file) -> HelperConfiguration? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(HelperConfiguration.self, from: data)
    }

    /// Writes the file if it changed (no write, no iCloud or disk churn, on every launch).
    public func save(to file: URL = file) throws {
        guard Self.load(from: file) != self else { return }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(self).write(to: file, options: .atomic)
    }

    /// The launch agent's plist name inside `Mina.app/Contents/Library/LaunchAgents`.
    public static let launchAgentPlist = "com.marcduerst.mina.helper.plist"
}

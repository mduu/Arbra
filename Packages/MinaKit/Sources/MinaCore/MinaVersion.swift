import Foundation

/// The version of Mina, shown by the CLI and the MCP server: the marketing version of the bundle the code runs in
/// (the app; the helper and the CLI sit inside it), so nothing has to be kept in step by hand.
public enum MinaVersion {
    public static let current: String =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "development build"
}

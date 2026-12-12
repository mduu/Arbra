import Foundation

/// The `.command` script that continues a session in an external terminal (pure parts unit-tested): it deletes
/// itself, changes into the directory and runs the program with its arguments, each quoted for the shell.
public enum ExternalTerminalScript {
    /// File name prefix of the scripts in the temporary directory.
    static let prefix = "mina-continue-"

    /// The script's text. Every value is single-quoted, so nothing in a path or an argument is interpreted.
    public static func script(executable: String, arguments: [String], directory: URL) -> String {
        let command = ([executable] + arguments).map(quoted).joined(separator: " ")
        return "#!/bin/zsh -l\nrm -f \"$0\"\ncd \(quoted(directory.path)) && \(command)\n"
    }

    /// Writes the script as an executable file in `folder` and returns its URL. Runs off the main actor.
    public static func write(
        executable: String, arguments: [String], directory: URL,
        in folder: URL = FileManager.default.temporaryDirectory
    ) async throws -> URL {
        let text = script(executable: executable, arguments: arguments, directory: directory)
        return try await Task.detached(priority: .userInitiated) {
            let file = folder.appending(path: "\(prefix)\(UUID().uuidString).command")
            try Data(text.utf8).write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
            return file
        }.value
    }

    /// `'…'` for the shell; a `'` inside becomes `'\''`.
    static func quoted(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

extension ExternalTerminalOpening {
    /// Continues a program in the external terminal: writes a self-deleting `.command` script and opens it there.
    public func run(
        executable: String, arguments: [String], in directory: URL, bundleIdentifier: String
    ) async throws {
        let script = try await ExternalTerminalScript.write(
            executable: executable, arguments: arguments, directory: directory)
        try await open(script, bundleIdentifier: bundleIdentifier)
    }
}

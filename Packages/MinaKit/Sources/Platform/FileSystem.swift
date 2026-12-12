import Foundation

/// File access for the container, behind a protocol so services can be tested in temporary folders.
///
/// Implementations coordinate with iCloud (`NSFileCoordinator`) and never run on the main actor.
public protocol FileSystem: Sendable {
    func read(_ url: URL) throws -> Data
    /// Writes atomically, creating missing folders.
    func write(_ data: Data, to url: URL) throws
    func remove(_ url: URL) throws
    func exists(_ url: URL) -> Bool
    func isDirectory(_ url: URL) -> Bool
    /// The entries of a folder, without hidden files; empty if the folder does not exist.
    func contents(of directory: URL) throws -> [URL]
    func createDirectory(_ url: URL) throws
}

/// The real file system, with file coordination so iCloud sees consistent files.
public struct CoordinatedFileSystem: FileSystem {
    public init() {}

    public func read(_ url: URL) throws -> Data {
        var result: Result<Data, Error> = .failure(CocoaError(.fileReadUnknown))
        var coordinationError: NSError?
        let coordinator = NSFileCoordinator(filePresenter: nil)
        coordinator.coordinate(readingItemAt: url, options: [], error: &coordinationError) { url in
            result = Result { try Data(contentsOf: url) }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }

    public func write(_ data: Data, to url: URL) throws {
        try createDirectory(url.deletingLastPathComponent())
        var result: Result<Void, Error> = .success(())
        var coordinationError: NSError?
        NSFileCoordinator(filePresenter: nil).coordinate(
            writingItemAt: url, options: .forReplacing, error: &coordinationError
        ) { url in
            result = Result { try data.write(to: url, options: .atomic) }
        }
        if let coordinationError { throw coordinationError }
        try result.get()
    }

    public func remove(_ url: URL) throws {
        var result: Result<Void, Error> = .success(())
        var coordinationError: NSError?
        NSFileCoordinator(filePresenter: nil).coordinate(
            writingItemAt: url, options: .forDeleting, error: &coordinationError
        ) { url in
            result = Result { try FileManager.default.removeItem(at: url) }
        }
        if let coordinationError { throw coordinationError }
        try result.get()
    }

    public func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    public func isDirectory(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    public func contents(of directory: URL) throws -> [URL] {
        guard isDirectory(directory) else { return [] }
        return try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
    }

    public func createDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}

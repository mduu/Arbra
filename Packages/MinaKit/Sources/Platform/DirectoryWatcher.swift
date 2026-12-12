#if os(macOS)
    import CoreServices
    import Foundation

    /// Reports changes below a folder with FSEvents (`specs/architecture.md` §4): no polling.
    ///
    /// Events are coalesced by FSEvents (`latency`); the handler gets the changed paths on a background queue.
    public final class DirectoryWatcher: @unchecked Sendable {
        private var stream: FSEventStreamRef?
        private let queue = DispatchQueue(label: "com.marcduerst.mina.watcher")
        private let handler: @Sendable ([String]) -> Void

        public init(url: URL, latency: TimeInterval = 0.3, handler: @escaping @Sendable ([String]) -> Void) {
            self.handler = handler
            var context = FSEventStreamContext(
                version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil,
                copyDescription: nil
            )
            let callback: FSEventStreamCallback = { _, info, count, paths, _, _ in
                guard let info else { return }
                let watcher = Unmanaged<DirectoryWatcher>.fromOpaque(info).takeUnretainedValue()
                let list = unsafeBitCast(paths, to: NSArray.self) as? [String] ?? []
                watcher.handler(Array(list.prefix(count)))
            }
            stream = FSEventStreamCreate(
                kCFAllocatorDefault, callback, &context, [url.path] as CFArray,
                FSEventStreamEventId(kFSEventStreamEventIdSinceNow), latency,
                FSEventStreamCreateFlags(kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents))
            if let stream {
                FSEventStreamSetDispatchQueue(stream, queue)
                FSEventStreamStart(stream)
            }
        }

        deinit {
            if let stream {
                FSEventStreamStop(stream)
                FSEventStreamInvalidate(stream)
                FSEventStreamRelease(stream)
            }
        }
    }
#endif

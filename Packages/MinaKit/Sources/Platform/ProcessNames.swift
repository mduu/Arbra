#if os(macOS)
    import Darwin
    import Foundation

    /// The executable name of a running process, to check a stored process id still belongs to what started it.
    public enum ProcessNames {
        public static func name(of pid: Int32) -> String? {
            var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
            let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
            guard length > 0 else { return nil }
            return URL(filePath: String(cString: buffer)).lastPathComponent
        }
    }
#endif

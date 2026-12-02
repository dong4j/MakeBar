import CoreServices
import Darwin
import Foundation

/// 将目录的 FSEvents 批次交给主线程。在释放回调上下文前停用事件流。
@MainActor
final class WorktreeFileEvents {
    struct Event {
        let path: String
        let flags: FSEventStreamEventFlags

        func has(_ mask: Int) -> Bool {
            flags & FSEventStreamEventFlags(mask) != 0
        }

        var requiresRescan: Bool {
            has(kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagRootChanged)
        }
    }

    private var stream: FSEventStreamRef?
    private let onEvents: ([Event]) -> Void

    init?(path: String, onEvents: @escaping ([Event]) -> Void) {
        self.onEvents = onEvents
        var context = FSEventStreamContext(
            version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil, release: nil, copyDescription: nil
        )
        let options = kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents
            | kFSEventStreamCreateFlagWatchRoot | kFSEventStreamCreateFlagNoDefer
        let paths = [path] as CFArray
        let sinceNow = FSEventStreamEventId(kFSEventStreamEventIdSinceNow)
        guard let stream = FSEventStreamCreate(nil, { _, info, count, paths, flags, _ in
            guard let info else { return }
            let watcher = Unmanaged<WorktreeFileEvents>.fromOpaque(info).takeUnretainedValue()
            let names = Unmanaged<NSArray>.fromOpaque(paths).takeUnretainedValue()
            MainActor.assumeIsolated {
                let events = (0..<count).compactMap { index -> Event? in
                    guard let name = names[index] as? String else { return nil }
                    return Event(path: name, flags: flags[index])
                }
                watcher.onEvents(events)
            }
        }, &context, paths, sinceNow, 0.15, FSEventStreamCreateFlags(options)) else {
            return nil
        }

        FSEventStreamSetDispatchQueue(stream, .main)
        guard FSEventStreamStart(stream) else {
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            return nil
        }
        self.stream = stream
    }

    /// FSEvents 报告物理路径，例如 /private/var。保留 Makefile 原路径作为项目标识。
    static func watchPath(for directory: URL) -> String {
        guard let resolved = realpath(directory.path, nil) else { return directory.path }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    isolated deinit {
        if let stream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
    }
}

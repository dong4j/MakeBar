import Darwin
import Dispatch
import Foundation
import Observation

/// 持有一次 target 执行的子进程和日志。生命周期由应用模型管理。
@MainActor
@Observable
public final class MakeRun {
    /// `stopping` 期间保留日志读取和停止按钮状态，直到 make 退出。
    public enum Phase: Equatable {
        case running
        case stopping
        case succeeded
        case failed(Int32?)
        case stopped

        public var isActive: Bool { self == .running || self == .stopping }

        public var label: String {
            switch self {
            case .running: "运行中"
            case .stopping: "停止中"
            case .succeeded: "已完成"
            case let .failed(code?): "失败 (\(code))"
            case .failed(nil): "失败"
            case .stopped: "已停止"
            }
        }
    }

    public let target: MakeTarget
    public private(set) var phase = Phase.running

    private static let readSize = 64 * 1024
    private static let logLimit = 256 * 1024

    private var output = Data()
    private var outputWasTrimmed = false

    @ObservationIgnored private let process = Process()
    @ObservationIgnored private let pipe = Pipe()
    @ObservationIgnored private var outputSource: (any DispatchSourceRead)?
    @ObservationIgnored private var processGroup: pid_t?
    @ObservationIgnored private let onFinish: (() -> Void)?

    public init(target: MakeTarget, onFinish: (() -> Void)? = nil) {
        self.target = target
        self.onFinish = onFinish
    }

    public var log: String {
        let prefix = outputWasTrimmed ? "（较早的输出已省略）\n" : ""
        return prefix + String(decoding: output, as: UTF8.self)
    }

    /// 在 Makefile 所在目录启动 make，用同一条管道按输出抵达顺序接收两种日志。
    public func start(in project: MakeProject) {
        let reader = pipe.fileHandleForReading
        let descriptor = reader.fileDescriptor
        guard fcntl(descriptor, F_SETFL, O_NONBLOCK) != -1 else {
            let error = NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
            failToStart(error)
            return
        }

        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.currentDirectoryURL = project.directoryURL
        // 登录 shell 提供 PATH。文件名和 target 作为独立参数传入。
        process.arguments = [
            "-lc", #"exec make -f "$1" -- "$2""#,
            "makebar", project.fileURL.lastPathComponent, target.name,
        ]
        process.environment = Self.environment()
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = pipe
        process.standardError = pipe
        process.terminationHandler = { [weak self] child in
            let code = child.terminationStatus
            let signaled = child.terminationReason == .uncaughtSignal
            DispatchQueue.main.async {
                self?.finish(code: code, signaled: signaled)
            }
        }

        do {
            try process.run()
        } catch {
            failToStart(error)
            return
        }

        let pid = process.processIdentifier
        if getpgid(pid) == pid {
            processGroup = pid
        }

        let source = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                _ = self?.readOutput()
            }
        }
        source.setCancelHandler {
            try? reader.close()
        }
        outputSource = source
        source.activate()
    }

    /// 停止 make 和仍在同组内的子进程，给服务留出执行退出逻辑的时间。
    public func stop() {
        guard phase == .running, process.isRunning else { return }
        guard sendSignal(SIGTERM) else { return }
        phase = .stopping

        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard let self, self.phase == .stopping, self.process.isRunning else { return }
            self.sendSignal(SIGKILL)
        }
    }

    private static func environment() -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        let inheritedPath = environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        // 从 Finder 启动时补齐常用工具路径，保留用户已有的 PATH 顺序。
        environment["PATH"] = inheritedPath + ":/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/local/sbin"
        return environment
    }

    @discardableResult
    private func sendSignal(_ signal: Int32) -> Bool {
        let recipient = processGroup.map { -$0 } ?? process.processIdentifier
        return Darwin.kill(recipient, signal) == 0
    }

    private func failToStart(_ error: any Error) {
        process.terminationHandler = nil
        try? pipe.fileHandleForWriting.close()
        try? pipe.fileHandleForReading.close()
        output.append(contentsOf: "无法启动 make：\(error.localizedDescription)\n".utf8)
        phase = .failed(nil)
        onFinish?()
    }

    /// 每次读取有限的数据，让高频输出的任务与面板操作共用主线程。
    private func readOutput() -> Bool {
        var buffer = [UInt8](repeating: 0, count: Self.readSize)
        let count = Darwin.read(pipe.fileHandleForReading.fileDescriptor, &buffer, Self.readSize)
        if count == 0 {
            closeOutput()
        }
        guard count > 0 else { return false }

        output.append(contentsOf: buffer.prefix(count))
        if output.count > Self.logLimit {
            output = Data(output.suffix(Self.logLimit))
            outputWasTrimmed = true
        }
        return true
    }

    private func closeOutput() {
        outputSource?.cancel()
        outputSource = nil
    }

    private func finish(code: Int32, signaled: Bool) {
        // 退出通知可能先于最后一次管道事件。排空已写入的输出再结算状态。
        for _ in 0..<4 {
            guard outputSource != nil, readOutput() else { break }
        }
        closeOutput()

        if phase == .stopping {
            phase = .stopped
        } else if code == 0, !signaled {
            phase = .succeeded
        } else {
            if signaled {
                output.append(contentsOf: "\n进程收到信号 \(code)\n".utf8)
            }
            phase = .failed(code)
        }
        onFinish?()
    }
}

import AVFoundation
import Foundation
import Observation

/// 保存各任务事件的音效开关，并让整个应用共用一个播放器。
@MainActor
@Observable
final class RunSounds {
    enum Event: String, CaseIterable, Identifiable {
        case started = "RunStarted"
        case succeeded = "RunSucceeded"
        case failed = "RunFailed"

        var id: Self { self }

        var title: String {
            switch self {
            case .started: "开始运行"
            case .succeeded: "运行成功"
            case .failed: "运行失败"
            }
        }
    }

    private static let enabledEventsKey = "enabledRunSounds"
    private let defaults: UserDefaults
    private var enabledEvents: Set<Event>
    @ObservationIgnored private var player: AVAudioPlayer?

    init(defaults: UserDefaults) {
        self.defaults = defaults
        enabledEvents = Set((defaults.stringArray(forKey: Self.enabledEventsKey) ?? []).compactMap(Event.init(rawValue:)))
    }

    func isEnabled(_ event: Event) -> Bool {
        enabledEvents.contains(event)
    }

    /// 每个事件独立更新，关闭试听窗口或重新启动应用后仍保留选择。
    func setEnabled(_ enabled: Bool, for event: Event) {
        if enabled {
            enabledEvents.insert(event)
        } else {
            enabledEvents.remove(event)
        }
        defaults.set(Event.allCases.filter(isEnabled).map(\.rawValue), forKey: Self.enabledEventsKey)
    }

    func playIfEnabled(_ event: Event) {
        guard isEnabled(event) else { return }
        play(event)
    }

    /// 试听与任务共用播放通道，后到的结果音可以中断短任务的开始音。
    func play(_ event: Event) {
        guard let url = Bundle.main.url(forResource: event.rawValue, withExtension: "wav"),
              let next = try? AVAudioPlayer(contentsOf: url) else { return }
        player?.stop()
        player = next
        next.play()
    }

    func stopPlayback() {
        player?.stop()
        player = nil
    }
}

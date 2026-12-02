import SwiftUI

/// 从任一面板打开的应用设置。试听直接播放样本，方便在开关关闭时比较。
struct RunSoundSettings: View {
    let sounds: RunSounds

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("运行音效")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            ForEach(RunSounds.Event.allCases) { event in
                HStack(spacing: 16) {
                    Toggle(isOn: Binding(
                        get: { sounds.isEnabled(event) },
                        set: { sounds.setEnabled($0, for: event) }
                    )) {
                        Text(event.title)
                    }
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .accessibilityLabel(Text(event.title))

                    Button {
                        sounds.play(event)
                    } label: {
                        Label("试听", systemImage: "speaker.wave.2")
                    }
                    .accessibilityLabel("试听\(event.title)音效")
                }
            }
        }
        .padding(20)
        .frame(width: 360)
        .fixedSize(horizontal: false, vertical: true)
    }
}

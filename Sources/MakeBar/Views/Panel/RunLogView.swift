import AppKit
import SwiftUI
import MakeBarCore

/// 显示所选 target 最近一次的输出，并提供折叠和跟随控制。
struct RunLogView: View {
    let run: MakeRun?
    let targetName: String?
    let isExpanded: Bool
    let onToggle: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var followsOutput = true

    private static let headerHeight: CGFloat = 40

    static func height(isExpanded: Bool) -> CGFloat {
        isExpanded ? headerHeight + 126 : headerHeight
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if isExpanded {
                logConsole(run?.log ?? "")
            }
        }
        .frame(height: Self.height(isExpanded: isExpanded))
    }

    /// 把标题和空白区域纳入同一个折叠按钮，日志操作保留各自的点击区。
    private var header: some View {
        HStack(spacing: 0) {
            Button(action: onToggle) {
                HStack(spacing: 9) {
                    Label("日志", systemImage: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.body.weight(.semibold))
                        .fixedSize()
                    Circle().fill(statusColor).frame(width: 7, height: 7).accessibilityHidden(true)
                    Text(verbatim: run?.phase.label ?? "就绪")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: Self.headerHeight)
                .padding(.horizontal, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isExpanded ? "已展开" : "已收起")
            .help(isExpanded ? "收起日志" : "展开日志")
            if let run, isExpanded {
                HStack(spacing: 6) {
                    Toggle("跟随输出", isOn: $followsOutput)
                        .toggleStyle(.button)
                    Button("复制日志", systemImage: "document.on.document") {
                        copyLog(run.log)
                    }
                    .labelStyle(.iconOnly)
                    .disabled(run.log.isEmpty)
                    .help("复制日志")
                }
                .fixedSize()
                .padding(.trailing, 10)
            }
        }
        .controlSize(.small)
        .background(PanelPalette.toolbar(for: colorScheme))
    }

    private var statusColor: Color {
        switch run?.phase {
        case .running: .blue
        case .stopping, .stopped: .orange
        case .failed: .red
        case .succeeded, nil: .green
        }
    }

    private var placeholder: String {
        if let run {
            return run.phase.isActive ? "等待命令输出…" : "命令未输出日志"
        }
        return targetName == nil ? "选择并运行 target 后，日志会显示在这里。" : "此 target 暂无运行记录。"
    }

    private func logConsole(_ log: String) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: log.isEmpty ? placeholder : log)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(logTextColor(isPlaceholder: log.isEmpty))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Color.clear
                        .frame(height: 1)
                        .id("log-bottom")
                        .accessibilityHidden(true)
                }
                .padding(9)
            }
            .onChange(of: log, initial: true) {
                if followsOutput { proxy.scrollTo("log-bottom", anchor: .bottom) }
            }
            .onChange(of: followsOutput) {
                if followsOutput { proxy.scrollTo("log-bottom", anchor: .bottom) }
            }
        }
        .background(PanelPalette.console(for: colorScheme), in: RoundedRectangle(cornerRadius: 7))
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .padding(.horizontal, 10)
        .padding(.bottom, 8)
    }

    private func logTextColor(isPlaceholder: Bool) -> Color {
        let opacity = isPlaceholder ? 0.65 : 0.94
        return colorScheme == .dark ? .white.opacity(opacity) : .black.opacity(opacity)
    }

    private func copyLog(_ log: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(log, forType: .string)
    }
}

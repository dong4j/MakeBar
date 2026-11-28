import SwiftUI

/// 面板的实色配色，避免菜单栏窗口的材质透出后方内容。
enum PanelPalette {
    static func selection(for scheme: ColorScheme) -> Color {
        Color.accentColor.opacity(scheme == .dark ? 0.24 : 0.12)
    }

    static func activity(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.45, green: 0.85, blue: 0.70)
            : Color(red: 0.04, green: 0.43, blue: 0.29)
    }

    static func warning(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 1, green: 0.77, blue: 0.40)
            : Color(red: 0.63, green: 0.34, blue: 0.04)
    }

    static func surface(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.045) : Color.white.opacity(0.85)
    }

    /// 背板保持不透明，遮住菜单栏窗口自带的材质。
    static func background(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.105, green: 0.118, blue: 0.141)
            : Color(red: 0.965, green: 0.972, blue: 0.982)
    }

    /// 工具栏与内容区使用相近色阶，保留操作区层次。
    static func toolbar(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.13, green: 0.145, blue: 0.17)
            : Color(red: 0.99, green: 0.992, blue: 0.995)
    }

    /// 项目列表使用独立底色，让当前选中项更容易辨认。
    static func sidebar(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.09, green: 0.102, blue: 0.122)
            : Color(red: 0.93, green: 0.945, blue: 0.965)
    }

    /// 日志底色随外观切换，并与对应的文字颜色配合。
    static func console(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.062, green: 0.073, blue: 0.09)
            : Color(red: 0.91, green: 0.925, blue: 0.945)
    }
}

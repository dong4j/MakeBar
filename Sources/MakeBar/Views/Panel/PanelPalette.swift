import SwiftUI

/// 面板的实色配色，避免菜单栏窗口的材质透出后方内容。
enum PanelPalette {
    /// 背板保持不透明，遮住菜单栏窗口自带的材质。
    static func background(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.105, green: 0.108, blue: 0.147)
            : Color(red: 0.977, green: 0.978, blue: 0.995)
    }

    /// 工具栏与内容区使用相近色阶，保留操作区层次。
    static func toolbar(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.14, green: 0.146, blue: 0.196)
            : Color(red: 0.961, green: 0.962, blue: 0.99)
    }

    /// 项目列表使用独立底色，让当前选中项更容易辨认。
    static func sidebar(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.126, green: 0.132, blue: 0.174)
            : Color(red: 0.945, green: 0.947, blue: 0.982)
    }

    static func accent(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.70, green: 0.69, blue: 1) : Color(red: 0.32, green: 0.27, blue: 0.73)
    }

    static func card(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.15, green: 0.155, blue: 0.207) : .white
    }

    /// 日志底色随外观切换，并与对应的文字颜色配合。
    static func console(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.062, green: 0.073, blue: 0.09)
            : Color(red: 0.91, green: 0.925, blue: 0.945)
    }
}

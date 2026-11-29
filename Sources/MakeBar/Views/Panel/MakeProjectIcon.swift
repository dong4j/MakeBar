import AppKit
import SwiftUI
import MakeBarCore

/// 从项目自身的资源加载应用图标，普通 Makefile 使用 GNU Make 官网的图标。
struct MakeProjectIcon: View {
    let project: MakeProject

    @State private var appIcon: NSImage?

    var body: some View {
        Group {
            if let appIcon {
                Image(nsImage: appIcon)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(decorative: "MakefileIcon")
                    .resizable()
                    .scaledToFit()
                    .padding(1)
                    .background(.white, in: RoundedRectangle(cornerRadius: 3))
            }
        }
        .accessibilityHidden(true)
        .task(id: project.directoryURL) {
            appIcon = Self.loadAppIcon(for: project)
        }
    }

    /// 只检查项目自己的常见资源位置，避免误用依赖或其他项目的图标。
    static func loadAppIcon(for project: MakeProject) -> NSImage? {
        let root = project.directoryURL
        let name = project.name
        let sourceRoots = [
            root.appendingPathComponent(name, isDirectory: true),
            root.appending(path: "Sources/\(name)", directoryHint: .isDirectory),
            root,
        ]
        let resources = sourceRoots.flatMap { [$0.appendingPathComponent("Resources", isDirectory: true), $0] }

        for directory in resources + [root.appendingPathComponent("scripts", isDirectory: true)] {
            if let icon = NSImage(contentsOf: directory.appendingPathComponent("\(name).icns")) {
                return icon
            }
            let catalogs = (try? FileManager.default.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: nil,
                options: .skipsHiddenFiles
            )) ?? []
            for catalog in catalogs where catalog.pathExtension == "xcassets" {
                if let icon = catalogIcon(in: catalog.appendingPathComponent("AppIcon.appiconset", isDirectory: true)) {
                    return icon
                }
            }
        }

        let buildDirectories = [".build", "build", ".build/xcode/Build/Products/Debug", ".build/xcode/Build/Products/Release"]
        for directory in [root] + buildDirectories.map({ root.appending(path: $0, directoryHint: .isDirectory) }) {
            let app = directory.appendingPathComponent("\(name).app", isDirectory: true)
            if let info = Bundle(url: app)?.infoDictionary,
               info["CFBundleIconFile"] != nil || info["CFBundleIconName"] != nil {
                return NSWorkspace.shared.icon(forFile: app.path)
            }
        }
        return nil
    }

    private struct IconManifest: Decodable {
        struct Entry: Decodable {
            let filename: String?
            let size: String?
            let scale: String?
            let idiom: String?
        }

        let images: [Entry]
    }

    /// 64 像素可同时覆盖 Retina 侧栏和项目标题，避免放大 16 点的小图。
    private static func catalogIcon(in directory: URL) -> NSImage? {
        let manifestURL = directory.appendingPathComponent("Contents.json")
        guard let data = try? Data(contentsOf: manifestURL),
              let manifest = try? JSONDecoder().decode(IconManifest.self, from: data) else { return nil }

        let entries = manifest.images.filter { $0.idiom == "mac" || $0.idiom == "universal" }
        let preferred = entries.filter { $0.size == "32x32" && $0.scale == "2x" }
        return (preferred + entries).lazy.compactMap {
            $0.filename.flatMap { NSImage(contentsOf: directory.appendingPathComponent($0)) }
        }.first
    }
}

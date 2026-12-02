import AppKit
import SwiftUI
import MakeBarCore

/// GitHub 项目显示所属账号的头像，其他 Makefile 使用 GNU Make 图标。
struct MakeProjectIcon: View {
    let project: MakeProject

    @State private var avatar: (directory: URL, image: NSImage)?

    var body: some View {
        Group {
            if let avatar, avatar.directory == project.directoryURL {
                Image(nsImage: avatar.image)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(decorative: "MakefileIcon")
                    .resizable()
                    .scaledToFit()
                    .padding(1)
                    .background(.white, in: Circle())
            }
        }
        .clipShape(Circle())
        .accessibilityHidden(true)
        .task(id: project.directoryURL) {
            let directory = project.directoryURL
            let image: NSImage?
            if let repository = await project.gitHubURL(), !Task.isCancelled {
                image = await GitHubOwnerAvatars.image(for: repository)
            } else {
                image = nil
            }
            if !Task.isCancelled { avatar = image.map { (directory, $0) } }
        }
    }
}

/// 侧栏和项目标题按 owner 共享请求及成功结果，加载失败后允许重试。
@MainActor
private enum GitHubOwnerAvatars {
    private static var requests: [String: Task<NSImage?, Never>] = [:]

    static func image(for repository: URL) async -> NSImage? {
        let owner = repository.deletingLastPathComponent().lastPathComponent.lowercased()
        if let request = requests[owner] {
            return await request.value
        }

        // GitHub 的账号头像地址也适用于组织，64 像素可覆盖 Retina 项目标题。
        guard let url = URL(string: "https://github.com/\(owner).png?size=64") else { return nil }
        let request = Task { () -> NSImage? in
            guard let (data, response) = try? await URLSession.shared.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return NSImage(data: data)
        }
        requests[owner] = request
        let image = await request.value
        if image == nil { requests[owner] = nil }
        return image
    }
}

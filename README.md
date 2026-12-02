# MakeBar

<p align="center">
  <img src="Resources/MakeBar/Assets.xcassets/AppIcon.appiconset/icon-128.png" width="96" alt="MakeBar app icon">
</p>

**English** · [简体中文](README.zh-CN.md)

MakeBar is a native macOS menu bar app for running Makefile targets across projects and watching their output in one place.

## Screenshots

**Menu bar panel** with a project tree, linked Git worktrees, and a running target.

<img src="docs/screenshots/menu-bar-panel.png" width="800" alt="MakeBar menu bar panel showing projects, a Git worktree, and the running run-direct target">

**Pinned window** with starred targets from multiple projects and the expanded log area.

<img src="docs/screenshots/pinned-window.png" width="800" alt="MakeBar pinned window showing four starred targets and the expanded log area">

## Features

- **Project tree.** Add individual Makefiles or import folders recursively. MakeBar skips hidden, dependency, and build directories and remembers your imports. Expand branches in the sidebar or use a row’s crosshair to open its directory in Finder.
- **Git worktrees.** Import a repository’s main checkout as a folder to track linked worktrees. The **Worktrees** group updates as worktrees and their Makefiles change, even with the panel closed. Stop monitoring from the group’s context menu or the project menu.
- **GitHub identification.** Projects with a GitHub `origin` show the repository owner’s avatar when available. MakeBar uses the GNU Make icon as a fallback. The pinned window also links to the GitHub repository in the project header.
- **Target search and stars.** Cards show targets and their `##` descriptions. Press `⌘F` to search names and descriptions, or filter for starred or running targets in the menu bar panel. The **Starred** view keeps favorites from every project across relaunches.
- **Concurrent runs and live logs.** Start and stop targets independently across projects. The log area starts collapsed and remembers your choice. Expand it to see stdout and stderr for the selected target, copy the output, or follow new lines. MakeBar keeps the most recent run per target for the current session and retains up to 256 KiB of its latest output.
- **Optional task sounds.** Open **… → Settings → Task sounds** (设置… → 运行音效) to preview and independently enable sounds for starting, succeeding, or failing. All three start off, and manually stopping a target plays no sound.
- **Pinned window and appearance.** Pin the panel as a resizable floating window with an adjustable sidebar and a project overview. Runs continue when you close the panel or unpin it. MakeBar follows the system appearance until you choose light or dark in the toolbar.

## Quick start

1. On macOS 14 or later, build and launch the app from the repository with `make run`. The build requires Xcode 26 or later and XcodeGen.
2. Click **M ▶** in the menu bar, then use **+** to add a Makefile or import a folder.
3. Select a project and click **▶** beside a target. Click **★** to save it to **Starred** (星标), or expand **Log** (日志) to watch its output.
4. Click the pin to open a floating window. The **Overview** (概览) tab shows the current Makefile, working directory, and target counts when a project is selected.

## Why it exists

Makefiles give my projects, including Starcat, Hexo, and Lane, a shared entry point for commands such as `build`, `run`, and `project`. I used to keep a separate VS Code window open for each project just to run those commands. MakeBar puts them in one menu bar panel and keeps their output close at hand.

## How it works

- MakeBar statically scans literal rules and `.PHONY` declarations in the selected file. Multi-line declarations and `##` descriptions are shown directly.
- Targets produced by variable expansion, pattern rules, or `include` are outside the current scanner.
- A selected target runs in a login `zsh` from the Makefile's directory. The command receives `/dev/null` as standard input, which suits build, launch, and other non-interactive targets.
- Stopping sends a termination signal to the target's process group. Services that detach their own process group remain managed by themselves.

## Development

You need macOS 14 or later, Xcode 26 or later, and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
make project  # Generate MakeBar.xcodeproj for Xcode
make build    # Build .build/xcode/Build/Products/Debug/MakeBar.app
make test     # Run Core parser and scanner tests
make run      # Build and launch the menu bar app
```

### Project layout

| Path | Purpose |
| --- | --- |
| `Sources/MakeBar/` | Application lifecycle, app model, menu bar windows, and panel UI |
| `Sources/MakeBarCore/` | Makefile parsing, project models, scanner, target execution, and run state |
| `Resources/MakeBar/` | App icon and menu bar template image |
| `Tests/MakeBarCoreTests/` | Core parser and directory-import tests |

## Contributing

Bug reports, documentation improvements, and small focused pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for local checks and issue details.

MakeBar is available under the [MIT License](LICENSE).

See the [GNU head artwork notice](Resources/MakeBar/GNUHead-LICENSE.txt) for the icon used by standalone Makefiles.

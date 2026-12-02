# MakeBar

<p align="center">
  <img src="Resources/MakeBar/Assets.xcassets/AppIcon.appiconset/icon-128.png" width="96" alt="MakeBar app icon">
</p>

**English** · [简体中文](README.zh-CN.md)

MakeBar is a native macOS menu bar app for running Makefile targets across personal projects and watching their output in one place.

## Why it exists

Makefiles are the shared entry point for many of my projects — Starcat, Hexo, Lane, and smaller experiments. Each project exposes shortcuts such as `build`, `run`, or `project`, so I rarely need to remember long commands. The problem was where those shortcuts lived: opening the Makefile extension in VS Code meant keeping a separate editor window open for every project. That worked, but it consumed memory and scattered simple launch actions across several windows.

MakeBar started as a small answer to that friction: click the menu bar icon, choose a project, hit play, and keep the logs nearby. It does not replace an editor or a full task runner. It gives Makefile workflows a tiny native home on macOS.

## Features

- Add Makefiles individually or import a directory tree. Dependency and build folders are skipped, and imported projects survive relaunches.
- Import a Git repository's main checkout as a directory to follow its linked worktrees. MakeBar updates the **Worktrees** group as checkouts and their Makefiles change, even with the panel closed. Use the group's context menu or project options to stop monitoring.
- Projects with a GitHub `origin` display the repository owner's avatar when available. Otherwise, MakeBar shows the GNU Make icon.
- Read targets and their `##` descriptions as cards. Press `⌘F` to search, or use the menu bar panel’s filter to see starred or running targets.
- Star frequently used targets and access them across projects after relaunching.
- Run targets concurrently and keep each project's target state separate.
- Show stdout and stderr as live output, with copy, follow-output, and stop controls.
- Pin the panel as a resizable, always-visible desktop window; unpinned targets keep running.
- Switch between light and dark appearance directly in the window.
- Collapse the log area by default; expanding and collapsing only changes the bottom area.

<p align="center">
  <img src="Resources/MakeBar/Assets.xcassets/AppIcon.appiconset/icon-512.png" width="240" alt="MakeBar icon with a folded Makefile document and the letter M">
</p>

## Usage

1. Launch MakeBar and click the **M** icon in the menu bar.
2. Click **+** and choose files or directories. Click anywhere on a directory row to fold or unfold its branch. The crosshair at the end of each Makefile row opens its directory in Finder, including when another project is selected.
3. Use the play and stop icons beside a target to control it. Click its star to add it to the **Starred** (星标) list above the projects.
4. Expand the bottom log bar to view the latest stdout and stderr.
5. Click the pin to open a floating desktop window. Switch between **Target** and **Overview** (概览) to see the current Makefile, working directory, and task counts. Drag the title bar to move the window, its edges to resize it, or the divider to resize the sidebar. Click the filled pin or close button to unpin.
6. Use the sun or moon button to choose light or dark appearance. MakeBar follows the system until you choose a theme.

MakeBar keeps the most recent run for each target in the current session. Output is retained up to 256 KiB, keeping the newest portion.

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

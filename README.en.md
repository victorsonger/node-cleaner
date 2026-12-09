# NodeCleaner

[简体中文](README.md) · English

NodeCleaner is a native macOS app for inspecting Node processes that keep running after you close an editor or AI client. Sort by memory, CPU, uptime, or PID. Expand a row to inspect the command and its parent processes before deciding what to end.

![NodeCleaner showing the command and parent chain for an expanded process](docs/images/en/main-window.png)

*Screenshots use sample processes and memory readings.*

## Build and run

On an Apple Silicon Mac with Xcode or the Xcode Command Line Tools installed, run the following commands from the repository root. The deployment target is macOS 13.0.

```sh
./build.sh
open NodeCleaner.app
```

The build script uses the system Swift compiler and applies an ad-hoc signature. No third-party dependencies are required. You can move the resulting app to Applications.

## Interface language

By default, NodeCleaner uses the first supported language in your macOS preferred languages. It displays Simplified Chinese for Chinese and falls back to English if neither language appears in the list. Open **Settings** (⌘,) and choose **System default**, **简体中文**, or **English** under **Language**. The change takes effect immediately and is remembered across launches.

## Inspect and clean up processes

- **Find orphans.** The Cleanable orphans view lists known detached Cursor workers and the Node processes in their trees. An ordinary Node service with launchd as its parent remains available for manual review.
- **Inspect a process.** Click its row to see its parent chain and full command. Copy the command or reveal the script or executable in Finder.
- **End selected processes.** Select rows to see their estimated memory footprint. **End selected** sends SIGTERM. Settings control whether to include descendants and whether to send SIGKILL to processes that remain after three seconds.
- **Quit the host app.** Select a host under **By app**, clear the search field, and select all its processes. If every process belongs to the same identifiable host instance, a **Quit** button appears with the app’s name. This closes the host and may discard unsaved work. Use **End selected** when you want to end only the selected processes and any descendants included by your settings.

## Menu bar panel

The panel shows the cleanable orphan count even when it is zero. When orphans are present, **Clean orphans** appears beside the count, with estimated memory savings below. The panel also shows swap usage, memory pressure, and the four largest Node processes by memory.

Use the open-window icon, **Open main window**, or ⌘O to dismiss the panel and open the main window.

<img src="docs/images/en/menu-panel.png" width="360" alt="Menu bar panel with two sample orphans and the Clean orphans action">

## Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| ⌘R | Refresh the list |
| ⌘A | Select all results in the current list |
| Space | Expand or collapse the focused row |
| Esc | Collapse details, then clear the selection |
| ⌘⌥S | Toggle the sidebar |
| ⌘, | Toggle settings |

## License

[MIT](LICENSE)

<div align="center">

<img src="docs/icon.png" width="128" alt="Till icon">

# Till

**Count down to anything from your Mac's menu bar.**

Trips, deadlines, birthdays and quick timers, live in your menu bar, with a native Liquid Glass interface.

[![Download](https://img.shields.io/badge/Download-Till.zip-FF6B66?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/coolstavo/Till/releases/latest/download/Till.zip)

![macOS 26+](https://img.shields.io/badge/macOS-26%2B-black?logo=apple)
![Swift](https://img.shields.io/badge/Swift-SwiftUI-F05138?logo=swift&logoColor=white)
![Apple silicon and Intel](https://img.shields.io/badge/Apple%20silicon%20%26%20Intel-universal-555)

<img src="docs/popover.png" width="470" alt="Till showing a live countdown and a list of upcoming dates">

</div>

## Features

| | |
|---|---|
| ⏳ **Live in your menu bar** | <img src="docs/menubar.png" height="22" alt="Menu bar showing 8d 2h"> The next countdown, or the one you pin, always in view |
| ✍️ **Your own countdowns** | Pick a title, emoji, date, time and colour |
| 🎂 **Yearly repeats** | Birthdays and holidays roll over to next year by themselves |
| ⏱ **Quick timers** | 5 minutes to 1½ hours in one click |
| 🔔 **Notifications** | A banner when a countdown reaches zero |
| ⚡️ **One shortcut away** | Press <kbd>⌥</kbd><kbd>⌘</kbd><kbd>K</kbd> anywhere |
| 💾 **Stays on your Mac** | Saved locally, with an automatic backup |

<table>
<tr>
<td align="center"><img src="docs/editor.png" width="400" alt="Adding a new countdown"><br><sub>Add or edit a countdown</sub></td>
<td align="center"><img src="docs/settings.png" width="400" alt="Settings window"><br><sub>Choose what the menu bar shows</sub></td>
</tr>
</table>

## Install

1. **[Download Till.zip](https://github.com/coolstavo/Till/releases/latest/download/Till.zip)** and unzip it.
2. Move **Till.app** to your **Applications** folder.
3. Open it once. macOS will warn that it can't verify the developer.
4. Go to **System Settings → Privacy & Security**, scroll down, and click **Open Anyway**.

The warning appears because the app is not notarized with a paid Apple Developer account. If you prefer the Terminal, this removes the download flag instead of steps 3 and 4:

```bash
xattr -dr com.apple.quarantine /Applications/Till.app
```

Requires macOS 26 or newer.

## Using Till

- **Click** the menu bar item, or press <kbd>⌥</kbd><kbd>⌘</kbd><kbd>K</kbd>, to open Till.
- **Add** a countdown with **+** or <kbd>⌘</kbd><kbd>N</kbd>. Use the quick buttons (+5 min, Tomorrow, Next week) or type any date and time.
- **Edit** with the ✏️ button, or click any countdown. Right-click for Pin, Edit and Delete.
- **Pin** a countdown to keep it in the menu bar. Otherwise Till shows whichever comes next.
- **Right-click** the menu bar item for Settings, Launch at Login and Quit.

Countdowns are saved in `~/Library/Application Support/Till/`.

## Shortcuts

| Action | Shortcut |
|---|---|
| Open Till | <kbd>⌥</kbd><kbd>⌘</kbd><kbd>K</kbd> |
| New countdown | <kbd>⌘</kbd><kbd>N</kbd> |
| Save countdown | <kbd>⌘</kbd><kbd>↩</kbd> |
| Cancel editing | <kbd>esc</kbd> |
| Settings | <kbd>⌘</kbd><kbd>,</kbd> |

## Build from source

Requires Xcode with the macOS 26 SDK.

```bash
git clone https://github.com/coolstavo/Till.git
cd Till
./build.sh --install
```

`./release.sh` creates the universal zip used for releases.

## Author

**Gustavo Henrique Costa Araújo**

[Website](https://gustavoworks.com) · [GitHub](https://github.com/coolstavo) · [LinkedIn](https://www.linkedin.com/in/gustavocostaaraujo)

# Teleport Cursor

A macOS menu bar app that moves the cursor from one display to another with a shortcut and remembers where it was on each one.

## Installation

Requires macOS 13 or later and two or more displays, with mirroring off. Works on Apple silicon and Intel Macs.

### Download

1. Download the `.dmg` file from the [latest release](https://github.com/gabriellinn/teleport-cursor/releases/latest).
2. Open it and drag **Teleport Cursor** to **Applications**.
3. Open the app from Applications. macOS blocks it the first time because it is not notarized by Apple.
4. Go to **System Settings > Privacy & Security**, scroll down and click **Open Anyway**. This is only needed once per version.

The app does not show in the Dock: look for the cursor icon in the menu bar, at the top right of the screen.

### Build from source

You need the Xcode Command Line Tools (`xcode-select --install`). Then run:

```bash
git clone https://github.com/gabriellinn/teleport-cursor.git
cd teleport-cursor
./scripts/build.sh --install
```

The script builds the app, copies it to `~/Applications` (your user's Applications folder) and opens it.

### Try it

Press `⌃⌥T` (Control + Option + T). The cursor jumps to the other display. Press it again and it returns to where it was.

## Configuration

Click the menu bar icon and choose **Settings…** You can also open the app again from the Applications folder to show the same window.

| Setting | What it does | Default |
| --- | --- | --- |
| **Shortcut** | The key combination that teleports the cursor | `⌃⌥T` |
| **Highlight cursor on arrival** | Shows a ring where the cursor landed | On |
| **Focus window on arrival** | Also moves the keyboard focus to the window under the cursor | Off |
| **Open at login** | Opens the app when you log in | Off |
| **Saved positions** | **Forget** clears them; the next jump goes to the center | – |

### Change the shortcut

1. In the settings window, click the button with the current shortcut.
2. Press the new combination. It must include `⌃`, `⌥` or `⌘`, or be a key from `F1` to `F20`. `Esc` cancels.
3. The new shortcut works right away. **Reset** brings back `⌃⌥T`.

### Focus the window too

With **Focus window on arrival** on, what you type goes to the window under the cursor after the jump, as if you had clicked it, but without pressing any button or link. If there is no window under the cursor, the front window of that display gets the focus. If the display has no windows, the focus stays where it was.

This works without any permission when each display shows a different app. If the same app has windows on both displays, macOS only lets Teleport Cursor choose between them with the Accessibility permission. To grant it, click the link under the option in the settings and enable Teleport Cursor in the list.

### Open at login

Turn on **Open at login**. If macOS asks for approval, it opens System Settings: enable Teleport Cursor in the list of login items.

## How the cursor moves

- When you teleport, the app saves the cursor's current position on that display.
- On the first visit to a display, the cursor goes to the center.
- With three or more displays, the shortcut goes through them from left to right, then starts over.
- Positions are kept after you quit the app or restart the Mac.

## Troubleshooting

**The shortcut does nothing.** Check that the icon is in the menu bar. If it isn't, open the app from the Applications folder. If it is, another app may be using the same combination: pick a different one in **Settings…**

**The Mac only beeps.** The app found no other display. Check the connection and make sure mirroring is off in System Settings > Displays.

**The icon doesn't show up.** The menu bar may be full. The shortcut still works, and you can open the app again to reach the settings.

**The cursor moves but the focus doesn't.** Check that **Focus window on arrival** is on. If it only fails between windows of the same app, the Accessibility permission is missing or belongs to an older version: in **System Settings > Privacy & Security > Accessibility**, remove Teleport Cursor with the **–** button, then grant it again from the settings window.

## Updating

Quit the app, then install the new version the same way as the first time, replacing the old one. Your settings are kept, but you need to grant the optional Accessibility permission again.

## Uninstalling

1. In the settings, turn off **Open at login**. Then choose **Quit** in the app's menu.
2. Move **Teleport Cursor** from the Applications folder to the Trash. If you built it from source, it is in `~/Applications`.
3. To also delete the saved shortcut and positions:

```bash
defaults delete local.teleport-cursor
```

## Development

Build the app into `build/` without installing:

```bash
./scripts/build.sh
```

Build the `.dmg` for a release, for Apple silicon and Intel:

```bash
./scripts/build.sh --dmg
```

Test the logic only:

```bash
swift run Checks
```

Also test with the connected displays (the cursor moves by itself for a moment):

```bash
swift run Checks --live
```

## License

[MIT](LICENSE)

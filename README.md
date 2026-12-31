# Teleport Cursor

A macOS menu bar app that moves the cursor from one display to another with a shortcut and remembers where it was on each one.

## Installation

### 1. Check the requirements

- macOS 13 or later
- Two or more displays, with mirroring off
- Xcode Command Line Tools, which include the Swift compiler

If you don't have the Command Line Tools yet, install them with:

```bash
xcode-select --install
```

### 2. Install the app

In Terminal, go to the project folder. Adjust the path if yours is somewhere else:

```bash
cd ~/projetos/teleport-cursor
```

Then build and install:

```bash
./scripts/build.sh --install
```

The script builds the app, copies it to `~/Applications` (your user's Applications folder) and opens it. The app does not show in the Dock: look for the cursor icon in the menu bar, at the top right of the screen.

### 3. Try it

Press `⌃⌥T` (Control + Option + T). The cursor jumps to the other display. Press it again and it returns to where it was.

## Configuration

Everything is in the menu bar icon's menu.

| Option | What it does | Default |
| --- | --- | --- |
| **Teleport Cursor** | Same as the shortcut | – |
| **Change Shortcut…** | Changes the key combination | `⌃⌥T` |
| **Highlight Cursor on Arrival** | Shows a ring where the cursor landed | On |
| **Open at Login** | Opens the app when you log in | Off |
| **Forget Saved Positions** | Clears the positions; the next jump goes to the center | – |
| **Quit** | Closes the app; the shortcut stops working | – |

### Change the shortcut

1. Click the icon and choose **Change Shortcut…**
2. Press the new combination. It must include `⌃`, `⌥` or `⌘`, or be a key from `F1` to `F20`.
3. The window closes by itself and the new shortcut works right away. `Esc` cancels.

### Open at login

Turn on **Open at Login**. If macOS asks for approval, it opens System Settings: enable Teleport Cursor in the list of login items.

## How the cursor moves

- When you teleport, the app saves the cursor's current position on that display.
- On the first visit to a display, the cursor goes to the center.
- With three or more displays, the shortcut goes through them from left to right, then starts over.
- Positions are kept after you quit the app or restart the Mac.

## Troubleshooting

**The shortcut does nothing.** Check that the icon is in the menu bar. If it isn't, open the app from `~/Applications`. If it is, another app may be using the same combination: pick a different one in **Change Shortcut…**

**The Mac only beeps.** The app found no other display. Check the connection and make sure mirroring is off in System Settings > Displays.

**The icon doesn't show up.** The menu bar may be full. Quit other menu bar apps and see if it appears.

## Updating

After changing the code, run the install command again. It replaces the installed version and keeps your settings.

## Uninstalling

1. In the app's menu, turn off **Open at Login** and choose **Quit**.
2. Move `~/Applications/Teleport Cursor.app` to the Trash.
3. To also delete the saved shortcut and positions:

```bash
defaults delete local.teleport-cursor
```

## Development

Build the app into `build/` without installing:

```bash
./scripts/build.sh
```

Test the logic only:

```bash
swift run Checks
```

Also test with the connected displays (the cursor moves by itself for a moment):

```bash
swift run Checks --live
```

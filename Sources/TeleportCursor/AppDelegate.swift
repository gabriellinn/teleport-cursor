import AppKit
import TeleportCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let teleporter = Teleporter()
    private let highlight = Highlight()
    private let windowFocuser = WindowFocuser()
    private lazy var settings = Settings(
        onShortcut: { [weak self] in self?.teleport() },
        positionsExist: { [weak self] in self?.teleporter.hasSavedPositions ?? false },
        clearPositions: { [weak self] in self?.teleporter.forgetPositions() },
        onEdgeOptions: { [weak self] in self?.edgeTeleporter.apply($0) }
    )
    private lazy var edgeTeleporter = EdgeTeleporter { [weak self] arrival, changedDisplay in
        if changedDisplay { self?.arrived(at: arrival) }
    }
    private lazy var settingsWindow = SettingsWindow(settings: settings)
    private var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMainMenu()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "cursorarrow.motionlines",
                                           accessibilityDescription: "Teleport Cursor")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        edgeTeleporter.apply(settings.edgeOptions)

        // The window explains the conflict and lets the user pick another shortcut.
        if !settings.shortcutIsActive { settingsWindow.show() }
    }

    // Opening the app again shows the settings, even if the menu bar icon is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        settingsWindow.show()
        return false
    }

    // Rebuilt each time it opens to reflect the current displays and shortcut.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.autoenablesItems = false
        let displayCount = Teleporter.displays().count

        let suffix = settings.shortcutIsActive ? settings.shortcut.label : "shortcut inactive"
        addItem(menu, "Teleport Cursor (\(suffix))", #selector(teleport)).isEnabled = displayCount > 1
        if displayCount < 2 {
            let notice = NSMenuItem(title: "Only one display connected", action: nil, keyEquivalent: "")
            notice.isEnabled = false
            menu.addItem(notice)
        }
        menu.addItem(.separator())
        addItem(menu, "Settings…", #selector(showSettings), key: ",")
        menu.addItem(.separator())
        addItem(menu, "Quit", #selector(quit), key: "q")
    }

    // Never visible in a menu bar app, but makes ⌘W and ⌘Q work in the settings window.
    private func makeMainMenu() -> NSMenu {
        let submenu = NSMenu()
        submenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        submenu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        let item = NSMenuItem()
        item.submenu = submenu
        let menu = NSMenu()
        menu.addItem(item)
        return menu
    }

    @discardableResult
    private func addItem(_ menu: NSMenu, _ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
        return item
    }

    @objc private func teleport() {
        guard let arrival = teleporter.teleport() else {
            NSSound.beep()
            return
        }
        settings.refresh()
        arrived(at: arrival)
    }

    private func arrived(at arrival: CGPoint) {
        if settings.showsHighlight { highlight.show(at: arrival) }
        if settings.focusesWindow { windowFocuser.focusWindow(at: arrival) }
    }

    @objc private func showSettings() { settingsWindow.show() }

    @objc private func quit() { NSApp.terminate(nil) }
}

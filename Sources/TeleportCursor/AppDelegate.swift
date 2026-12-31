import AppKit
import ServiceManagement
import TeleportCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let highlightKey = "showHighlight"

    private let teleporter = Teleporter()
    private let highlight = Highlight()
    private let shortcutWindow = ShortcutWindow()
    private lazy var globalShortcut = GlobalShortcut { [weak self] in self?.teleport() }
    private var shortcut = Shortcut.load()
    private var shortcutIsActive = false
    private var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: [Self.highlightKey: true])
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "cursorarrow.motionlines",
                                           accessibilityDescription: "Teleport Cursor")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        shortcutIsActive = globalShortcut.activate(shortcut)
        if !shortcutIsActive {
            showAlert("The shortcut \(shortcut.label) is already in use",
                      "Choose another one from the menu bar icon, under “Change Shortcut…”.")
        }
    }

    // Rebuilt each time it opens to reflect the current displays, shortcut and login item.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.autoenablesItems = false
        let displayCount = Teleporter.displays().count

        let suffix = shortcutIsActive ? shortcut.label : "shortcut inactive"
        addItem(menu, "Teleport Cursor (\(suffix))", #selector(teleport)).isEnabled = displayCount > 1
        if displayCount < 2 {
            let notice = NSMenuItem(title: "Only one display connected", action: nil, keyEquivalent: "")
            notice.isEnabled = false
            menu.addItem(notice)
        }
        menu.addItem(.separator())
        addItem(menu, "Change Shortcut…", #selector(changeShortcut))
        addItem(menu, "Highlight Cursor on Arrival", #selector(toggleHighlight)).state =
            UserDefaults.standard.bool(forKey: Self.highlightKey) ? .on : .off
        addItem(menu, "Open at Login", #selector(toggleLoginItem)).state =
            SMAppService.mainApp.status == .enabled ? .on : .off
        addItem(menu, "Forget Saved Positions", #selector(forgetPositions))
        menu.addItem(.separator())
        addItem(menu, "Quit", #selector(quit))
    }

    @discardableResult
    private func addItem(_ menu: NSMenu, _ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    @objc private func teleport() {
        guard let arrival = teleporter.teleport() else {
            NSSound.beep()
            return
        }
        if UserDefaults.standard.bool(forKey: Self.highlightKey) {
            highlight.show(at: arrival)
        }
    }

    @objc private func changeShortcut() {
        // Turns the current one off so it can also be typed in the window.
        globalShortcut.deactivate()
        shortcutWindow.open(current: shortcut, onPick: { [weak self] picked in
            guard let self, self.globalShortcut.activate(picked) else { return false }
            self.shortcut = picked
            picked.save()
            return true
        }, onClose: { [weak self] in
            guard let self else { return }
            self.shortcutIsActive = self.globalShortcut.activate(self.shortcut)
        })
    }

    @objc private func toggleHighlight() {
        let current = UserDefaults.standard.bool(forKey: Self.highlightKey)
        UserDefaults.standard.set(!current, forKey: Self.highlightKey)
    }

    @objc private func toggleLoginItem() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
                if SMAppService.mainApp.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                }
            }
        } catch {
            showAlert("Could not change Open at Login", error.localizedDescription)
        }
    }

    @objc private func forgetPositions() { teleporter.forgetPositions() }

    @objc private func quit() { NSApp.terminate(nil) }

    private func showAlert(_ title: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}

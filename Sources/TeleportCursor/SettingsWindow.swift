import AppKit
import SwiftUI

final class SettingsWindow: NSObject, NSWindowDelegate {
    private let settings: Settings
    private var window: NSWindow?

    init(settings: Settings) {
        self.settings = settings
    }

    func show() {
        let window = self.window ?? makeWindow()
        self.window = window
        settings.refresh()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        // Follows the content's size, which grows when a message wraps.
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(settings: settings)))
        window.styleMask = [.titled, .closable]
        window.title = "Teleport Cursor"
        window.isReleasedWhenClosed = false
        window.delegate = self
        // Otherwise the edges would not work while this window is in front.
        window.acceptsMouseMovedEvents = true
        window.center()
        return window
    }

    func windowDidBecomeKey(_ notification: Notification) { settings.refresh() }

    // Otherwise the global shortcut would stay off while another app is in use.
    func windowDidResignKey(_ notification: Notification) { settings.stopRecording() }

    func windowWillClose(_ notification: Notification) { settings.stopRecording() }
}

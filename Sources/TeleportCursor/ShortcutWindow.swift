import AppKit
import Carbon.HIToolbox

/// Small window that waits for the next key combination.
final class ShortcutWindow: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var monitor: Any?
    private var onClose: (() -> Void)?
    private let message = NSTextField(wrappingLabelWithString: "")

    /// `onPick` returns `false` if the shortcut could not be registered.
    func open(current: Shortcut, onPick: @escaping (Shortcut) -> Bool, onClose: @escaping () -> Void) {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        self.onClose = onClose

        message.stringValue = "Press the new shortcut.\nCurrent: \(current.label)\n\nEsc cancels."
        message.alignment = .center
        message.frame = NSRect(x: 20, y: 15, width: 300, height: 90)

        let newWindow = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 340, height: 120),
                                 styleMask: [.titled, .closable], backing: .buffered, defer: false)
        newWindow.title = "Change Shortcut"
        newWindow.isReleasedWhenClosed = false
        newWindow.delegate = self
        newWindow.contentView?.addSubview(message)
        newWindow.center()
        window = newWindow

        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let window = self.window, window.isKeyWindow else { return event }
            let mods = event.modifierFlags.intersection([.command, .control, .option, .shift])
            if Int(event.keyCode) == kVK_Escape, mods.isEmpty {
                window.close()
            } else if let shortcut = Shortcut(event: event) {
                if onPick(shortcut) {
                    window.close()
                } else {
                    self.message.stringValue = "\(shortcut.label) is already in use.\nTry another combination."
                }
            } else {
                self.message.stringValue = "Include ⌃, ⌥ or ⌘ in the combination,\nor use a key from F1 to F20."
            }
            return nil
        }
        NSApp.activate(ignoringOtherApps: true)
        newWindow.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        window = nil
        onClose?()
        onClose = nil
    }
}

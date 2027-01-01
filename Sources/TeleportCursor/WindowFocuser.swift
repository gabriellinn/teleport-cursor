import AppKit
import ApplicationServices
import TeleportCore

/// Gives keyboard focus to the window under the cursor, as a click would, but without pressing
/// whatever is there. With the Accessibility permission it picks the exact window; without it,
/// it can only bring that window's app forward.
final class WindowFocuser {
    // Off the main thread because an unresponsive app can delay its answers.
    private let queue = DispatchQueue(label: "window-focuser", qos: .userInteractive)

    static var isAllowed: Bool { AXIsProcessTrusted() }

    /// Adds the app to the Accessibility list, through the system prompt, and opens that list.
    static func requestPermission() {
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        let page = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: page) { NSWorkspace.shared.open(url) }
    }

    /// Leaves the focus alone if the display at `point` has no windows.
    func focusWindow(at point: CGPoint) {
        let isAllowed = Self.isAllowed
        let displays = Teleporter.displays()
        queue.async {
            let candidates = WindowPicker.windows(at: point, in: WindowPicker.onScreen(), displays: displays)
            // Some apps keep invisible helper windows, which Accessibility does not list.
            if isAllowed, candidates.contains(where: Self.focus) { return }
            if let first = candidates.first { Self.activateApp(first.pid) }
        }
    }

    private static func activateApp(_ pid: pid_t) {
        guard let app = NSRunningApplication(processIdentifier: pid), !app.isActive else { return }
        app.activate(options: [])
    }

    private static func focus(_ target: WindowInfo) -> Bool {
        let app = AXUIElementCreateApplication(target.pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        guard let windows = value(app, kAXWindowsAttribute) as? [AXUIElement],
              let window = windows.first(where: { matches(frame(of: $0), target.frame) })
        else { return false }

        // The window goes first so the app does not come forward with one from another display.
        AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        return AXUIElementSetAttributeValue(app, kAXFrontmostAttribute as CFString, kCFBooleanTrue) == .success
    }

    private static func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var result: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &result) == .success ? result : nil
    }

    private static func frame(of window: AXUIElement) -> CGRect? {
        var frame = CGRect.zero
        guard let position = value(window, kAXPositionAttribute),
              let size = value(window, kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID(),
              AXValueGetValue(position as! AXValue, .cgPoint, &frame.origin),
              AXValueGetValue(size as! AXValue, .cgSize, &frame.size)
        else { return nil }
        return frame
    }

    private static func matches(_ a: CGRect?, _ b: CGRect) -> Bool {
        guard let a else { return false }
        return abs(a.minX - b.minX) < 2 && abs(a.minY - b.minY) < 2
            && abs(a.width - b.width) < 2 && abs(a.height - b.height) < 2
    }
}

import AppKit
import Carbon.HIToolbox
import ServiceManagement

/// The app's settings, shared by the menu and the settings window.
final class Settings: ObservableObject {
    private static let highlightKey = "showHighlight"
    private static let focusKey = "focusWindow"

    @Published private(set) var shortcut = Shortcut.load()
    @Published private(set) var shortcutIsActive = false
    @Published private(set) var isRecording = false
    @Published private(set) var shortcutError: String?
    @Published private(set) var opensAtLogin = false
    @Published private(set) var loginError: String?
    @Published private(set) var hasSavedPositions = false
    @Published private(set) var focusesWindow: Bool
    @Published private(set) var picksExactWindow = false
    @Published var showsHighlight: Bool {
        didSet { UserDefaults.standard.set(showsHighlight, forKey: Self.highlightKey) }
    }
    @Published var edgeOptions = EdgeOptions.load() {
        didSet {
            edgeOptions.save()
            onEdgeOptions(edgeOptions)
        }
    }

    private let globalShortcut: GlobalShortcut
    private let positionsExist: () -> Bool
    private let clearPositions: () -> Void
    private let onEdgeOptions: (EdgeOptions) -> Void
    private var monitor: Any?

    init(onShortcut: @escaping () -> Void,
         positionsExist: @escaping () -> Bool,
         clearPositions: @escaping () -> Void,
         onEdgeOptions: @escaping (EdgeOptions) -> Void) {
        UserDefaults.standard.register(defaults: [Self.highlightKey: true])
        showsHighlight = UserDefaults.standard.bool(forKey: Self.highlightKey)
        focusesWindow = UserDefaults.standard.bool(forKey: Self.focusKey)
        globalShortcut = GlobalShortcut(action: onShortcut)
        self.positionsExist = positionsExist
        self.clearPositions = clearPositions
        self.onEdgeOptions = onEdgeOptions
        activateShortcut()
        refresh()
    }

    /// Rereads what can change outside the settings window.
    func refresh() {
        opensAtLogin = SMAppService.mainApp.status == .enabled
        hasSavedPositions = positionsExist()
        picksExactWindow = WindowFocuser.isAllowed
    }

    func setFocusesWindow(_ enabled: Bool) {
        focusesWindow = enabled
        UserDefaults.standard.set(enabled, forKey: Self.focusKey)
        refresh()
    }

    // MARK: Shortcut

    func toggleRecording() {
        isRecording ? stopRecording() : startRecording()
    }

    private func startRecording() {
        // Turns the current one off so it can also be typed.
        globalShortcut.deactivate()
        shortcutError = nil
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.record(event)
            return nil
        }
    }

    func stopRecording() {
        guard isRecording else { return }
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        isRecording = false
        activateShortcut()
    }

    func resetShortcut() {
        stopRecording()
        shortcut = .standard
        shortcut.save()
        activateShortcut()
    }

    private func record(_ event: NSEvent) {
        let mods = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if Int(event.keyCode) == kVK_Escape, mods.isEmpty {
            shortcutError = nil
            stopRecording()
        } else if let picked = Shortcut(event: event) {
            guard globalShortcut.activate(picked) else {
                shortcutError = "\(picked.label) is already in use. Try another combination."
                return
            }
            shortcut = picked
            picked.save()
            stopRecording()
        } else {
            shortcutError = "Include ⌃, ⌥ or ⌘, or use a key from F1 to F20."
        }
    }

    private func activateShortcut() {
        shortcutIsActive = globalShortcut.activate(shortcut)
        shortcutError = shortcutIsActive
            ? nil : "\(shortcut.label) is already in use. Choose another shortcut."
    }

    // MARK: Login item and positions

    func setOpensAtLogin(_ enabled: Bool) {
        loginError = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            loginError = error.localizedDescription
        }
        if enabled, SMAppService.mainApp.status == .requiresApproval {
            loginError = "Allow Teleport Cursor in System Settings to finish."
            SMAppService.openSystemSettingsLoginItems()
        }
        refresh()
    }

    func forgetPositions() {
        clearPositions()
        refresh()
    }
}

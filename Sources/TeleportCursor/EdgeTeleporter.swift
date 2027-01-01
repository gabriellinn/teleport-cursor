import AppKit
import TeleportCore

/// The choices for teleporting at the edges, as saved between launches.
struct EdgeOptions: Equatable {
    enum Trigger: String, CaseIterable {
        case always, control, option, shift, command

        var flag: CGEventFlags? {
            switch self {
            case .always: return nil
            case .control: return .maskControl
            case .option: return .maskAlternate
            case .shift: return .maskShift
            case .command: return .maskCommand
            }
        }

        var label: String {
            switch self {
            case .always: return "Always"
            case .control: return "While holding ⌃ Control"
            case .option: return "While holding ⌥ Option"
            case .shift: return "While holding ⇧ Shift"
            case .command: return "While holding ⌘ Command"
            }
        }
    }

    var isOn = false
    var trigger = Trigger.always
    // The menu bar and the Dock live on the other two, so those are opt-in.
    var edges: Set<Edge> = [.left, .right]
    var showsGlow = true

    private static let key = "edges"

    static func load() -> EdgeOptions {
        var options = EdgeOptions()
        guard let saved = UserDefaults.standard.dictionary(forKey: key) else { return options }
        options.isOn = saved["on"] as? Bool ?? options.isOn
        options.trigger = (saved["trigger"] as? String).flatMap(Trigger.init) ?? options.trigger
        options.edges = (saved["edges"] as? [String]).map { Set($0.compactMap(Edge.init)) } ?? options.edges
        options.showsGlow = saved["glow"] as? Bool ?? options.showsGlow
        return options
    }

    func save() {
        UserDefaults.standard.set([
            "on": isOn, "trigger": trigger.rawValue,
            "edges": edges.map(\.rawValue).sorted(), "glow": showsGlow,
        ] as [String: Any], forKey: Self.key)
    }
}

/// Watches the mouse and carries the cursor across the outer edges. Needs no permission.
final class EdgeTeleporter {
    private static let glowReach: CGFloat = 80

    private let onArrival: (_ point: CGPoint, _ changedDisplay: Bool) -> Void
    private let glow = EdgeGlow()
    private var options = EdgeOptions()
    private var crossing = EdgeCrossing()
    private var displays: [Display] = []
    private var monitors: [Any] = []
    private var screenObserver: NSObjectProtocol?
    private var glowTimer: Timer?

    init(onArrival: @escaping (_ point: CGPoint, _ changedDisplay: Bool) -> Void) {
        self.onArrival = onArrival
    }

    func apply(_ options: EdgeOptions) {
        self.options = options
        // Holding a key already shows intent, so the edge barely resists.
        crossing = EdgeCrossing(edges: options.edges, resistance: options.trigger == .always ? 45 : 5)
        hideGlow()
        if options.isOn, !options.edges.isEmpty { start() } else { stop() }
    }

    private func start() {
        guard monitors.isEmpty else { return }
        displays = Teleporter.displays()
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.displays = Teleporter.displays()
            self?.crossing.reset()
            self?.hideGlow()
        }
        // The global monitor skips events sent to this app's own windows; the local one sees them.
        // Dragging sends other events, so it never crosses an edge.
        let global = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] in
            self?.mouseMoved($0)
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            self?.mouseMoved(event)
            return event
        }
        monitors = [global, local].compactMap { $0 }
    }

    private func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        screenObserver.map(NotificationCenter.default.removeObserver)
        screenObserver = nil
    }

    private func mouseMoved(_ event: NSEvent) {
        guard let source = event.cgEvent else { return }
        let point = source.location
        guard isTriggered(source.flags) else {
            crossing.reset()
            hideGlow()
            return
        }
        let delta = CGVector(dx: event.deltaX, dy: event.deltaY)
        if let arrival = crossing.move(to: point, by: delta, at: event.timestamp, displays: displays),
           Teleporter.moveCursor(to: arrival) {
            updateGlow(at: arrival)
            let origin = displays.first { $0.bounds.insetBy(dx: -1, dy: -1).contains(point) }
            onArrival(arrival, origin?.bounds.contains(arrival) == false)
        } else {
            updateGlow(at: point)
        }
    }

    private func isTriggered(_ flags: CGEventFlags) -> Bool {
        options.trigger.flag.map(flags.contains) ?? true
    }

    // MARK: Glow

    private func updateGlow(at point: CGPoint) {
        guard options.showsGlow,
              let near = crossing.nearestEdge(to: point, within: Self.glowReach, displays: displays)
        else {
            hideGlow()
            return
        }
        glow.show(near.edge, of: near.display.bounds, beside: point,
                  strength: 1 - near.distance / Self.glowReach)
        guard glowTimer == nil else { return }
        // Releasing the key or using the shortcut sends no mouse event, so look again while lit.
        glowTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self, let cursor = Teleporter.cursorPosition() else { return }
            if self.isTriggered(CGEventSource.flagsState(.combinedSessionState)) {
                self.updateGlow(at: cursor)
            } else {
                self.hideGlow()
            }
        }
    }

    private func hideGlow() {
        glowTimer?.invalidate()
        glowTimer = nil
        if glow.isVisible { glow.hide() }
    }
}

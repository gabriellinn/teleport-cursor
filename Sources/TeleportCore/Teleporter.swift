import ColorSync
import CoreGraphics
import Foundation

/// Reads the displays, moves the cursor and keeps positions between launches.
public final class Teleporter {
    private static let key = "positions"
    private let defaults: UserDefaults
    private var planner: Planner

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.dictionary(forKey: Self.key) as? [String: [Double]] ?? [:]
        planner = Planner(positions: saved.compactMapValues {
            $0.count == 2 ? CGPoint(x: $0[0], y: $0[1]) : nil
        })
    }

    public static func cursorPosition() -> CGPoint? {
        CGEvent(source: nil)?.location
    }

    public static func displays() -> [Display] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }
        return ids.prefix(Int(count)).map { id in
            // The UUID survives reconnecting the display; the numeric id may change.
            let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue()
            let name = uuid.flatMap { CFUUIDCreateString(nil, $0) as String? } ?? "display-\(id)"
            return Display(id: name, bounds: CGDisplayBounds(id))
        }
    }

    @discardableResult
    public static func moveCursor(to point: CGPoint) -> Bool {
        // Otherwise macOS ignores the mouse for a quarter of a second after the jump.
        CGEventSource(stateID: .combinedSessionState)?.localEventsSuppressionInterval = 0
        return CGWarpMouseCursorPosition(point) == .success
    }

    /// Returns the arrival point, or `nil` if there is no other display.
    @discardableResult
    public func teleport() -> CGPoint? {
        guard let cursor = Self.cursorPosition(),
              let target = planner.teleport(from: cursor, displays: Self.displays()),
              Self.moveCursor(to: target)
        else { return nil }
        save()
        return target
    }

    public var hasSavedPositions: Bool { !planner.positions.isEmpty }

    public func forgetPositions() {
        planner.forget()
        save()
    }

    private func save() {
        defaults.set(planner.positions.mapValues { [Double($0.x), Double($0.y)] },
                     forKey: Self.key)
    }
}

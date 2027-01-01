import CoreGraphics
import Foundation

/// An on-screen window, in Quartz global coordinates.
public struct WindowInfo: Equatable {
    public let pid: pid_t
    public let frame: CGRect

    public init(pid: pid_t, frame: CGRect) {
        self.pid = pid
        self.frame = frame
    }
}

public enum WindowPicker {
    /// Windows that belong to the display containing `point`, best choice first: the ones under
    /// the point, as a click would pick, then the others. Each group is ordered front to back.
    /// A window that spans displays belongs to the one that shows most of it.
    public static func windows(at point: CGPoint, in windows: [WindowInfo],
                               displays: [Display]) -> [WindowInfo] {
        guard let target = displays.first(where: { $0.bounds.contains(point) }) else { return [] }
        let onTarget = windows.filter { window in
            let visible = overlap(window.frame, target.bounds)
            return visible > 0 && displays.allSatisfy {
                $0 == target || overlap(window.frame, $0.bounds) < visible
            }
        }
        return onTarget.filter { $0.frame.contains(point) } + onTarget.filter { !$0.frame.contains(point) }
    }

    /// Regular windows on screen, front to back. Needs no permission.
    public static func onScreen() -> [WindowInfo] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[CFString: Any]] ?? []
        return list.compactMap { info in
            // Layer 0 leaves out the Dock, the menu bar and floating panels.
            guard info[kCGWindowLayer] as? Int == 0,
                  info[kCGWindowAlpha] as? Double ?? 0 > 0,
                  let pid = info[kCGWindowOwnerPID] as? Int32,
                  let bounds = info[kCGWindowBounds] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds),
                  frame.width >= 50, frame.height >= 50
            else { return nil }
            return WindowInfo(pid: pid, frame: frame)
        }
    }

    private static func overlap(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let common = a.intersection(b)
        return common.isNull ? 0 : common.width * common.height
    }
}

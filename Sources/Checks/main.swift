import CoreGraphics
import Foundation
import TeleportCore

var failures = 0
func check(_ name: String, _ ok: Bool) {
    print(ok ? "ok    \(name)" : "FAIL  \(name)")
    if !ok { failures += 1 }
}
func near(_ a: CGPoint?, _ b: CGPoint, _ tolerance: CGFloat = 0.01) -> Bool {
    guard let a else { return false }
    return abs(a.x - b.x) <= tolerance && abs(a.y - b.y) <= tolerance
}

let a = Display(id: "a", bounds: CGRect(x: 0, y: 0, width: 1000, height: 500))
let b = Display(id: "b", bounds: CGRect(x: 1000, y: -200, width: 2000, height: 1000))
let c = Display(id: "c", bounds: CGRect(x: -800, y: 0, width: 800, height: 600))

var p = Planner()
check("a single display does not teleport", p.teleport(from: .zero, displays: [a]) == nil)
check("first visit goes to the center",
      near(p.teleport(from: CGPoint(x: 123, y: 45), displays: [a, b]), CGPoint(x: 2000, y: 300)))
check("returns to the previous position",
      near(p.teleport(from: CGPoint(x: 1500, y: -100), displays: [a, b]), CGPoint(x: 123, y: 45)))
check("remembers the second display too",
      near(p.teleport(from: CGPoint(x: 9, y: 9), displays: [b, a]), CGPoint(x: 1500, y: -100)))

p = Planner()
var point = CGPoint(x: -400, y: 300)
var visited: [CGFloat] = []
for _ in 0..<3 {
    point = p.teleport(from: point, displays: [a, b, c])!
    visited.append(point.x)
}
check("cycles through three displays", visited == [500, 2000, -400])

p = Planner(positions: ["b": CGPoint(x: 1, y: 1)])
check("target never leaves the display",
      b.bounds.contains(p.teleport(from: .zero, displays: [a, b])!))
p = Planner()
_ = p.teleport(from: CGPoint(x: 500, y: 250), displays: [a, b])
let smaller = Display(id: "a", bounds: CGRect(x: 0, y: 0, width: 600, height: 300))
check("a resolution change keeps the proportion",
      near(p.teleport(from: CGPoint(x: 1500, y: 0), displays: [smaller, b]), CGPoint(x: 300, y: 150)))

let onA = WindowInfo(pid: 1, frame: CGRect(x: 10, y: 10, width: 300, height: 300))
let onB = WindowInfo(pid: 2, frame: CGRect(x: 1200, y: 0, width: 800, height: 600))
let mostlyB = WindowInfo(pid: 3, frame: CGRect(x: 900, y: 0, width: 500, height: 300))
let offScreen = WindowInfo(pid: 4, frame: CGRect(x: 9000, y: 9000, width: 500, height: 300))
let all = [onA, mostlyB, offScreen, onB]
check("picks the windows of the arrival display, front first",
      WindowPicker.windows(at: CGPoint(x: 2000, y: 300), in: all, displays: [a, b]) == [mostlyB, onB])
check("prefers the window under the cursor",
      WindowPicker.windows(at: CGPoint(x: 1900, y: 500), in: all, displays: [a, b]) == [onB, mostlyB])
check("a spanning window belongs to a single display",
      WindowPicker.windows(at: CGPoint(x: 5, y: 5), in: all, displays: [a, b]) == [onA])
check("an empty display has nothing to focus",
      WindowPicker.windows(at: CGPoint(x: -5, y: 5), in: all, displays: [a, b, c]).isEmpty)

// Live test: really moves the cursor, then puts it back.
if CommandLine.arguments.contains("--live") {
    let displays = Teleporter.displays()
    for display in displays {
        let center = CGPoint(x: display.bounds.midX, y: display.bounds.midY)
        let found = WindowPicker.windows(at: center, in: WindowPicker.onScreen(), displays: displays)
        print("front window on \(display.bounds): \(found.first.map { "pid \($0.pid) \($0.frame)" } ?? "none")")
    }
    print("displays: \(displays.map { $0.bounds })")
    let suite = "teleport-cursor-checks"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    let start = Teleporter.cursorPosition()!
    let origin = displays.first { $0.bounds.contains(start) }
    let target = Teleporter(defaults: defaults).teleport()
    usleep(150_000)
    let arrival = Teleporter.cursorPosition()!
    check("live: cursor changed displays",
          target != nil && origin?.bounds.contains(arrival) == false && near(arrival, target!, 2))
    // A new instance per jump proves the position was persisted.
    for _ in 1..<max(displays.count, 2) {
        Teleporter(defaults: defaults).teleport()
        usleep(150_000)
    }
    check("live: returned to the starting position", near(Teleporter.cursorPosition(), start, 2))
    defaults.removePersistentDomain(forName: suite)
}
exit(failures == 0 ? 0 : 1)

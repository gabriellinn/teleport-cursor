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

// Edges. `a` and `b` sit side by side, `b` taller; `above` is stacked on `a`.
func cross(_ edges: Set<Edge>, from start: CGPoint, by delta: CGVector, events: Int = 20,
           interval: TimeInterval = 0.01, resistance: CGFloat = 45, displays: [Display]) -> CGPoint? {
    var crossing = EdgeCrossing(edges: edges, resistance: resistance)
    for event in 0..<events {
        if let arrival = crossing.move(to: start, by: delta, at: Double(event) * interval,
                                       displays: displays) { return arrival }
    }
    return nil
}
let every = Set(Edge.allCases)
let out = (left: CGVector(dx: -10, dy: 0), right: CGVector(dx: 10, dy: 0),
           up: CGVector(dx: 0, dy: -10), down: CGVector(dx: 0, dy: 10))
check("edge: one display wraps left to right",
      near(cross(every, from: CGPoint(x: 0, y: 200), by: out.left, displays: [a]), CGPoint(x: 998, y: 200)))
check("edge: one display wraps right to left, short of maxX",
      near(cross(every, from: CGPoint(x: 999.9, y: 200), by: out.right, displays: [a]), CGPoint(x: 2, y: 200)))
check("edge: top goes to the bottom of the same display",
      near(cross(every, from: CGPoint(x: 300, y: 0), by: out.up, displays: [a, b]), CGPoint(x: 300, y: 498)))
check("edge: bottom goes to the top of the same display",
      near(cross(every, from: CGPoint(x: 1500, y: 799.9), by: out.down, displays: [a, b]), CGPoint(x: 1500, y: -198)))
check("edge: left crosses every display in the row",
      near(cross(every, from: CGPoint(x: -800, y: 300), by: out.left, displays: [a, b, c]), CGPoint(x: 2998, y: 300)))
check("edge: right crosses back",
      near(cross(every, from: CGPoint(x: 2999.9, y: 300), by: out.right, displays: [a, b, c]), CGPoint(x: -798, y: 300)))
check("edge: height is adjusted to a shorter display",
      near(cross(every, from: CGPoint(x: 2999.9, y: 700), by: out.right, displays: [a, b]), CGPoint(x: 2, y: 490)))
check("edge: nothing happens where another display is next to it",
      cross(every, from: CGPoint(x: 1000, y: 700), by: out.left, displays: [a, b]) == nil)
let above = Display(id: "above", bounds: CGRect(x: -300, y: -900, width: 1600, height: 900))
check("edge: stacked displays wrap each on its own row",
      near(cross(every, from: CGPoint(x: 0, y: 200), by: out.left, displays: [a, above]), CGPoint(x: 998, y: 200)))
check("edge: the side facing a stacked display is not an edge",
      cross(every, from: CGPoint(x: 500, y: 0), by: out.up, displays: [a, above]) == nil)
check("edge: a disabled edge does nothing",
      cross([.right, .top, .bottom], from: CGPoint(x: 0, y: 200), by: out.left, displays: [a]) == nil)
check("edge: corners are left for hot corners",
      cross(every, from: CGPoint(x: 0, y: 3), by: out.left, displays: [a]) == nil)
check("edge: reaching the edge without insisting does nothing",
      cross(every, from: CGPoint(x: 0, y: 200), by: CGVector(dx: -900, dy: 0), events: 3, displays: [a]) == nil)
check("edge: sliding along the edge does nothing",
      cross(every, from: CGPoint(x: 0, y: 200), by: CGVector(dx: -2, dy: 10), events: 200, displays: [a]) == nil)
check("edge: pushes with pauses in between do not add up",
      cross(every, from: CGPoint(x: 0, y: 200), by: out.left, interval: 0.4, displays: [a]) == nil)
check("edge: moving away does nothing",
      cross(every, from: CGPoint(x: 0, y: 200), by: out.right, displays: [a]) == nil)
check("edge: low resistance crosses on the first push",
      cross(every, from: CGPoint(x: 0, y: 200), by: out.left, events: 2, resistance: 5, displays: [a]) != nil)
do {
    // macOS reports the jump itself as movement in the first event after it.
    var crossing = EdgeCrossing(edges: every)
    var arrival: CGPoint?
    var time = 0.0
    while arrival == nil { time += 0.01; arrival = crossing.move(to: CGPoint(x: 0, y: 200), by: out.left, at: time, displays: [a]) }
    var bounced = crossing.move(to: arrival!, by: CGVector(dx: 998, dy: 0), at: time + 0.11, displays: [a]) != nil
    for step in 0..<20 {
        let next = crossing.move(to: CGPoint(x: arrival!.x - CGFloat(step) * 0.2, y: 200), by: CGVector(dx: -1, dy: 0),
                                 at: time + 0.12 + Double(step) * 0.01, displays: [a])
        bounced = bounced || next != nil
    }
    check("edge: a jump does not bounce back", !bounced)
}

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

import CoreGraphics

/// A display, in Quartz global coordinates (origin at the top left).
public struct Display: Equatable {
    public let id: String
    public let bounds: CGRect

    public init(id: String, bounds: CGRect) {
        self.id = id
        self.bounds = bounds
    }
}

/// Decides where the cursor goes and remembers where it was on each display.
/// Positions are fractions (0 to 1) of the bounds, so they survive resolution changes.
public struct Planner {
    public private(set) var positions: [String: CGPoint]

    public init(positions: [String: CGPoint] = [:]) {
        self.positions = positions
    }

    /// Saves the current position and returns the target on the next display, left to right.
    /// Returns `nil` if there are fewer than two displays.
    public mutating func teleport(from cursor: CGPoint, displays: [Display]) -> CGPoint? {
        guard displays.count > 1 else { return nil }
        let sorted = displays.sorted {
            ($0.bounds.minX, $0.bounds.minY) < ($1.bounds.minX, $1.bounds.minY)
        }
        let current = sorted.firstIndex { $0.bounds.contains(cursor) }
            ?? sorted.indices.min {
                distance(cursor, sorted[$0].bounds) < distance(cursor, sorted[$1].bounds)
            }!

        let origin = sorted[current]
        positions[origin.id] = CGPoint(
            x: clamp((cursor.x - origin.bounds.minX) / origin.bounds.width, 0, 1),
            y: clamp((cursor.y - origin.bounds.minY) / origin.bounds.height, 0, 1)
        )

        let target = sorted[(current + 1) % sorted.count]
        let fraction = positions[target.id] ?? CGPoint(x: 0.5, y: 0.5)
        // maxX/maxY already belong to the neighboring display, hence the -1.
        return CGPoint(
            x: clamp(target.bounds.minX + fraction.x * target.bounds.width,
                     target.bounds.minX, target.bounds.maxX - 1),
            y: clamp(target.bounds.minY + fraction.y * target.bounds.height,
                     target.bounds.minY, target.bounds.maxY - 1)
        )
    }

    public mutating func forget() {
        positions = [:]
    }
}

private func clamp(_ value: CGFloat, _ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
    min(max(value, lower), upper)
}

private func distance(_ p: CGPoint, _ r: CGRect) -> CGFloat {
    hypot(p.x - clamp(p.x, r.minX, r.maxX), p.y - clamp(p.y, r.minY, r.maxY))
}

import CoreGraphics
import Foundation

public enum Edge: String, CaseIterable {
    case left, right, top, bottom

    public var isVertical: Bool { self == .left || self == .right }
}

/// Turns mouse movement into jumps to the opposite side: left and right cross the whole row of
/// displays; top and bottom stay on the same display.
public struct EdgeCrossing {
    /// Macs clamp the cursor a fraction of a point short of `maxX` and `maxY`.
    private static let tolerance: CGFloat = 2
    /// Corners are left alone because macOS uses them for hot corners.
    private static let corner: CGFloat = 10
    /// Keeps one big movement, or the jump itself, from counting as a whole push.
    private static let maxStep: CGFloat = 15
    private static let pause: TimeInterval = 0.25
    private static let cooldown: TimeInterval = 0.1

    /// Edges that can be crossed.
    public var edges: Set<Edge>
    /// How far the mouse has to keep moving against the edge, in points.
    public var resistance: CGFloat

    private var pushed: Edge?
    private var push: CGFloat = 0
    private var lastTime = -TimeInterval.infinity
    private var lastJump = -TimeInterval.infinity

    public init(edges: Set<Edge> = [], resistance: CGFloat = 45) {
        self.edges = edges
        self.resistance = resistance
    }

    /// Call on every mouse movement. Returns the arrival point when the push is strong enough.
    public mutating func move(to point: CGPoint, by delta: CGVector, at time: TimeInterval,
                              displays: [Display]) -> CGPoint? {
        guard let near = nearestEdge(to: point, within: Self.tolerance, displays: displays),
              time - lastJump >= Self.cooldown
        else {
            reset()
            return nil
        }
        defer { lastTime = time }
        // The movement that reaches the edge does not count, only what comes after it.
        guard near.edge == pushed, time - lastTime <= Self.pause else {
            pushed = near.edge
            push = 0
            return nil
        }
        let (outward, along): (CGFloat, CGFloat)
        switch near.edge {
        case .left: (outward, along) = (-delta.dx, delta.dy)
        case .right: (outward, along) = (delta.dx, delta.dy)
        case .top: (outward, along) = (-delta.dy, delta.dx)
        case .bottom: (outward, along) = (delta.dy, delta.dx)
        }
        // Sliding along the edge, as on a scroll bar, is not a push.
        push = max(0, push + min(outward - abs(along) / 2, Self.maxStep))
        guard push >= resistance else { return nil }
        reset()
        lastJump = time
        return Self.opposite(of: point, edge: near.edge, on: near.display, displays: displays)
    }

    public mutating func reset() {
        pushed = nil
        push = 0
    }

    /// The closest enabled outer edge within `reach`, or `nil`. An edge is outer when no display
    /// lies beyond it, not even one that touches just part of it.
    public func nearestEdge(to point: CGPoint, within reach: CGFloat,
                            displays: [Display]) -> (edge: Edge, display: Display, distance: CGFloat)? {
        guard let display = Self.display(at: point, in: displays) else { return nil }
        let bounds = display.bounds
        return edges.compactMap { edge -> (edge: Edge, display: Display, distance: CGFloat)? in
            let distance: CGFloat
            switch edge {
            case .left: distance = point.x - bounds.minX
            case .right: distance = bounds.maxX - point.x
            case .top: distance = point.y - bounds.minY
            case .bottom: distance = bounds.maxY - point.y
            }
            let inside = edge.isVertical
                ? point.y >= bounds.minY + Self.corner && point.y <= bounds.maxY - Self.corner
                : point.x >= bounds.minX + Self.corner && point.x <= bounds.maxX - Self.corner
            guard inside, distance <= reach,
                  Self.neighbor(of: display, toward: edge, near: point, in: displays) == nil
            else { return nil }
            return (edge, display, max(distance, 0))
        }.min { $0.distance < $1.distance }
    }

    private static func opposite(of point: CGPoint, edge: Edge, on display: Display,
                                 displays: [Display]) -> CGPoint {
        var target = display
        if edge.isVertical {
            let direction: Edge = edge == .left ? .right : .left
            while let next = neighbor(of: target, toward: direction, near: point, in: displays) {
                target = next
            }
        }
        let bounds = target.bounds
        let x = clamp(point.x, bounds.minX + corner, bounds.maxX - corner)
        let y = clamp(point.y, bounds.minY + corner, bounds.maxY - corner)
        switch edge {
        case .left: return CGPoint(x: bounds.maxX - tolerance, y: y)
        case .right: return CGPoint(x: bounds.minX + tolerance, y: y)
        case .top: return CGPoint(x: x, y: bounds.maxY - tolerance)
        case .bottom: return CGPoint(x: x, y: bounds.minY + tolerance)
        }
    }

    /// The next display in that direction that shares part of the edge's span, closest first.
    private static func neighbor(of display: Display, toward edge: Edge, near point: CGPoint,
                                 in displays: [Display]) -> Display? {
        let from = display.bounds
        return displays.compactMap { other -> (display: Display, gap: CGFloat, offset: CGFloat)? in
            let to = other.bounds
            let gap: CGFloat
            switch edge {
            case .left: gap = from.minX - to.maxX
            case .right: gap = to.minX - from.maxX
            case .top: gap = from.minY - to.maxY
            case .bottom: gap = to.minY - from.maxY
            }
            let overlap = edge.isVertical
                ? min(from.maxY, to.maxY) - max(from.minY, to.minY)
                : min(from.maxX, to.maxX) - max(from.minX, to.minX)
            guard other != display, gap > -1, overlap > 0 else { return nil }
            let offset = edge.isVertical
                ? abs(point.y - clamp(point.y, to.minY, to.maxY))
                : abs(point.x - clamp(point.x, to.minX, to.maxX))
            return (other, gap, offset)
        }.min { ($0.gap, $0.offset) < ($1.gap, $1.offset) }?.display
    }

    private static func display(at point: CGPoint, in displays: [Display]) -> Display? {
        displays.first { $0.bounds.contains(point) }
            ?? displays.min { distance(point, $0.bounds) < distance(point, $1.bounds) }
    }
}

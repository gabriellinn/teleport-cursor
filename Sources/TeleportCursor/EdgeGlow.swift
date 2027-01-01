import AppKit
import TeleportCore

/// A blue cloud that drifts on the edge, beside the cursor. It gets stronger as the cursor gets
/// closer.
final class EdgeGlow {
    static let length: CGFloat = 380
    static let depth: CGFloat = 110

    private static let blue = CGColor(red: 0.16, green: 0.48, blue: 1, alpha: 1)
    private static let lightBlue = CGColor(red: 0.36, green: 0.68, blue: 1, alpha: 1)

    private var panel: OverlayPanel?
    private var edge: Edge?
    private var scale: CGFloat = 0

    var isVisible: Bool { panel != nil }

    /// `strength` goes from 0 to 1.
    func show(_ edge: Edge, of display: CGRect, beside point: CGPoint, strength: CGFloat) {
        let frame = Self.frame(edge, of: display, beside: point)
        let scale = NSScreen.screens.map(\.backingScaleFactor).max() ?? 2
        if panel == nil || edge != self.edge || scale != self.scale {
            hide()
            let panel = OverlayPanel(quartzFrame: frame)
            panel.canvas.addSublayer(Self.makeLayer(
                edge, scale: scale,
                reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            ))
            panel.alphaValue = strength
            panel.orderFrontRegardless()
            self.panel = panel
            self.edge = edge
            self.scale = scale
        } else {
            panel?.move(toQuartz: frame)
            panel?.alphaValue = strength
        }
    }

    func hide() {
        panel?.orderOut(nil)
        panel = nil
        edge = nil
    }

    private static func frame(_ edge: Edge, of display: CGRect, beside point: CGPoint) -> CGRect {
        // Stays inside the display, so it never shows on a neighboring one.
        let y = clamp(point.y - length / 2, display.minY, display.maxY - length)
        let x = clamp(point.x - length / 2, display.minX, display.maxX - length)
        switch edge {
        case .left: return CGRect(x: display.minX, y: y, width: depth, height: length)
        case .right: return CGRect(x: display.maxX - depth, y: y, width: depth, height: length)
        case .top: return CGRect(x: x, y: display.minY, width: length, height: depth)
        case .bottom: return CGRect(x: x, y: display.maxY - depth, width: length, height: depth)
        }
    }

    static func makeLayer(_ edge: Edge, scale: CGFloat, reduceMotion: Bool) -> CALayer {
        // Drawn for the left edge, then turned to face the others.
        let root = CALayer()
        root.bounds = CGRect(x: 0, y: 0, width: depth, height: length)
        root.contentsScale = scale

        // Puffs drift and breathe at unrelated paces, so the cloud never seems to repeat.
        let puffs = [makePuff(blue, reach: 86, length: 290, offset: 0),
                     makePuff(lightBlue, reach: 66, length: 170, offset: -66),
                     makePuff(lightBlue, reach: 58, length: 160, offset: 70)]
        let paces: [(drift: CGFloat, period: CFTimeInterval)] = [(20, 2.3), (34, 1.7), (-36, 1.9)]
        for (puff, pace) in zip(puffs, paces) {
            puff.contentsScale = scale
            root.addSublayer(puff)
            guard !reduceMotion else { continue }
            sway(puff, "transform.translation.y", from: -pace.drift, to: pace.drift, period: pace.period)
            sway(puff, "transform.scale.x", from: 0.75, to: 1.25, period: pace.period * 0.7)
            sway(puff, "opacity", from: 0.65, to: 1, period: pace.period * 0.9)
        }

        let angle: CGFloat
        switch edge {
        case .left: angle = 0
        case .right: angle = .pi
        case .top: angle = -.pi / 2
        case .bottom: angle = .pi / 2
        }
        root.setAffineTransform(CGAffineTransform(rotationAngle: angle))
        let size = edge.isVertical ? root.bounds.size : CGSize(width: length, height: depth)
        root.position = CGPoint(x: size.width / 2, y: size.height / 2)
        return root
    }

    /// Centered on the edge: only the half facing the screen shows.
    private static func makePuff(_ color: CGColor, reach: CGFloat, length: CGFloat, offset: CGFloat) -> CALayer {
        let puff = CAGradientLayer()
        puff.type = .radial
        puff.bounds = CGRect(x: 0, y: 0, width: reach * 2, height: length)
        puff.position = CGPoint(x: 0, y: Self.length / 2 + offset)
        (puff.startPoint, puff.endPoint) = (CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 1))
        // Follows a bell curve, so the cloud fades out without a visible outline.
        let stops = stride(from: 0.0, through: 1, by: 0.125)
        puff.locations = stops.map { NSNumber(value: $0) }
        puff.colors = stops.map { color.copy(alpha: 0.4 * (exp(-4 * $0 * $0) - exp(-4)))! }
        return puff
    }

    private static func sway(_ layer: CALayer, _ keyPath: String, from: CGFloat, to: CGFloat,
                             period: CFTimeInterval) {
        let animation = CABasicAnimation(keyPath: keyPath)
        animation.fromValue = from
        animation.toValue = to
        animation.duration = period
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(animation, forKey: keyPath)
    }
}

private func clamp(_ value: CGFloat, _ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
    min(max(value, lower), upper)
}

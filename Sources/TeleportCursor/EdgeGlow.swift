import AppKit
import TeleportCore

/// A soft light on the edge, beside the cursor. It brightens as the cursor gets closer.
final class EdgeGlow {
    static let length: CGFloat = 280
    static let depth: CGFloat = 36

    private static let lightBlue = CGColor(red: 0.45, green: 0.74, blue: 1, alpha: 1)
    private static let blue = CGColor(red: 0.16, green: 0.48, blue: 1, alpha: 1)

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
            panel.canvas.addSublayer(Self.makeLayer(edge, scale: scale))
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

    static func makeLayer(_ edge: Edge, scale: CGFloat) -> CALayer {
        let size = edge.isVertical ? CGSize(width: depth, height: length) : CGSize(width: length, height: depth)
        let root = CALayer()
        root.frame = CGRect(origin: .zero, size: size)

        // Half an ellipse of light, centered on the edge. Layers measure y from the bottom up.
        let light = CAGradientLayer()
        light.type = .radial
        light.frame = root.bounds
        light.colors = [lightBlue.copy(alpha: 0.75)!, blue.copy(alpha: 0.35)!, blue.copy(alpha: 0)!]
        light.locations = [0, 0.4, 1]
        let line = CAGradientLayer()
        let clear = blue.copy(alpha: 0)!
        line.colors = [clear, blue, lightBlue, blue, clear]
        line.cornerRadius = 1.5
        let thickness: CGFloat = 3
        switch edge {
        case .left:
            (light.startPoint, light.endPoint) = (CGPoint(x: 0, y: 0.5), CGPoint(x: 1, y: 1))
            line.frame = CGRect(x: 0, y: 0, width: thickness, height: length)
        case .right:
            (light.startPoint, light.endPoint) = (CGPoint(x: 1, y: 0.5), CGPoint(x: 0, y: 1))
            line.frame = CGRect(x: depth - thickness, y: 0, width: thickness, height: length)
        case .top:
            (light.startPoint, light.endPoint) = (CGPoint(x: 0.5, y: 1), CGPoint(x: 1, y: 0))
            line.frame = CGRect(x: 0, y: depth - thickness, width: length, height: thickness)
        case .bottom:
            (light.startPoint, light.endPoint) = (CGPoint(x: 0.5, y: 0), CGPoint(x: 1, y: 1))
            line.frame = CGRect(x: 0, y: 0, width: length, height: thickness)
        }
        if !edge.isVertical {
            (line.startPoint, line.endPoint) = (CGPoint(x: 0, y: 0.5), CGPoint(x: 1, y: 0.5))
        }
        for layer in [root, light, line] { layer.contentsScale = scale }
        root.addSublayer(light)
        root.addSublayer(line)
        return root
    }
}

private func clamp(_ value: CGFloat, _ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
    min(max(value, lower), upper)
}

import AppKit

/// Shows where the cursor landed.
final class Highlight {
    private var panel: NSPanel?

    func show(at point: CGPoint) {
        panel?.orderOut(nil)
        // Quartz measures y from the top down; AppKit, from the bottom up on the primary screen.
        guard let primary = NSScreen.screens.first else { return }
        let center = NSPoint(x: point.x, y: primary.frame.height - point.y)
        let side = PortalAnimation.side
        let newPanel = NSPanel(contentRect: NSRect(x: center.x - side / 2, y: center.y - side / 2,
                                                   width: side, height: side),
                               styleMask: [.borderless, .nonactivatingPanel],
                               backing: .buffered, defer: false)
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = false
        newPanel.ignoresMouseEvents = true
        newPanel.isReleasedWhenClosed = false
        newPanel.level = .screenSaver
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]

        let view = NSView(frame: NSRect(x: 0, y: 0, width: side, height: side))
        view.wantsLayer = true
        newPanel.contentView = view
        panel = newPanel
        newPanel.orderFrontRegardless()

        let screen = NSScreen.screens.first { NSMouseInRect(center, $0.frame, false) } ?? primary
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            newPanel.orderOut(nil)
            if self?.panel === newPanel { self?.panel = nil }
        }
        view.layer?.addSublayer(PortalAnimation.makeLayer(
            scale: screen.backingScaleFactor,
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        ))
        CATransaction.commit()
    }
}

/// A small portal in the app icon's colors: a ring spins shut on the cursor,
/// then a ripple and a few sparks burst out of it.
enum PortalAnimation {
    static let side: CGFloat = 200
    static let duration: CFTimeInterval = 0.8

    private static let cyan = CGColor(red: 0.36, green: 0.91, blue: 0.96, alpha: 1)
    private static let blue = CGColor(red: 0.33, green: 0.52, blue: 0.95, alpha: 1)
    private static let purple = CGColor(red: 0.62, green: 0.34, blue: 0.94, alpha: 1)

    // Eases that start fast and settle softly.
    private static let settle = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
    private static let close = CAMediaTimingFunction(controlPoints: 0.5, 0, 0.2, 1)
    private static let linear = CAMediaTimingFunction(name: .linear)

    static func makeLayer(scale: CGFloat, reduceMotion: Bool) -> CALayer {
        let root = CALayer()
        root.frame = CGRect(x: 0, y: 0, width: side, height: side)

        let glow = makeGlow()
        let ring = makeRing(diameter: 130, width: 7)
        root.addSublayer(glow)
        root.addSublayer(ring)

        if reduceMotion {
            ring.transform = CATransform3DMakeScale(0.5, 0.5, 1)
            animate(glow, "opacity", [0, 0.8, 0], [0, 0.2, 1])
            animate(ring, "opacity", [0, 1, 1, 0], [0, 0.2, 0.6, 1])
        } else {
            animate(glow, "opacity", [0, 0.45, 1, 0], [0, 0.2, 0.45, 1])
            animate(glow, "transform.scale", [1, 0.6, 1], [0, 0.45, 1], [close, settle])

            animate(ring, "opacity", [0, 1, 1, 0], [0, 0.1, 0.42, 0.55])
            animate(ring, "transform.scale", [1.2, 0.16], [0, 0.5], [close])
            animate(ring, "transform.rotation.z", [0, -Double.pi * 1.2], [0, 0.55], [close])

            let ripple = makeRing(diameter: 150, width: 3)
            root.addSublayer(ripple)
            animate(ripple, "opacity", [0, 0, 0.9, 0], [0, 0.42, 0.46, 1])
            animate(ripple, "transform.scale", [0.15, 0.15, 1], [0, 0.42, 1], [linear, settle])

            addSparks(to: root)
        }
        setScale(scale, on: root)
        return root
    }

    private static func makeGlow() -> CALayer {
        let glow = CAGradientLayer()
        glow.type = .radial
        glow.frame = centered(120)
        glow.colors = [cyan.copy(alpha: 0.6)!, blue.copy(alpha: 0.25)!, purple.copy(alpha: 0)!]
        glow.locations = [0, 0.45, 1]
        glow.startPoint = CGPoint(x: 0.5, y: 0.5)
        glow.endPoint = CGPoint(x: 1, y: 1)
        glow.opacity = 0
        return glow
    }

    private static func makeRing(diameter: CGFloat, width: CGFloat) -> CALayer {
        // The shadow sits on a parent because the mask would cut it off.
        let ring = CALayer()
        ring.frame = centered(diameter)
        ring.shadowColor = blue
        ring.shadowOpacity = 0.9
        ring.shadowRadius = 7
        ring.shadowOffset = .zero
        ring.opacity = 0

        let gradient = CAGradientLayer()
        gradient.type = .conic
        gradient.frame = ring.bounds
        gradient.colors = [cyan, blue, purple, blue, cyan]
        gradient.startPoint = CGPoint(x: 0.5, y: 0.5)
        gradient.endPoint = CGPoint(x: 0.5, y: 0)

        let mask = CAShapeLayer()
        mask.frame = ring.bounds
        mask.path = CGPath(ellipseIn: ring.bounds.insetBy(dx: width / 2, dy: width / 2), transform: nil)
        mask.fillColor = nil
        mask.strokeColor = CGColor(gray: 0, alpha: 1)
        mask.lineWidth = width
        gradient.mask = mask
        ring.addSublayer(gradient)
        return ring
    }

    private static func addSparks(to root: CALayer) {
        let count = 10
        for index in 0..<count {
            // Alternating sizes and distances keep it from looking like a clock face.
            let isLarge = index.isMultiple(of: 2)
            let size: CGFloat = isLarge ? 6 : 4
            let reach: CGFloat = isLarge ? 78 : 56
            let angle = CGFloat(index) / CGFloat(count) * 2 * .pi + 0.3

            let spark = CALayer()
            spark.frame = centered(size)
            spark.cornerRadius = size / 2
            spark.backgroundColor = isLarge ? cyan : purple
            spark.shadowColor = spark.backgroundColor
            spark.shadowOpacity = 1
            spark.shadowRadius = 3
            spark.shadowOffset = .zero
            spark.opacity = 0
            root.addSublayer(spark)

            let times = [0, 0.44, 1]
            animate(spark, "opacity", [0, 0, 1, 0], [0, 0.44, 0.48, 0.95])
            animate(spark, "transform.scale", [1, 1, 0.3], times)
            animate(spark, "transform.translation.x", [0, 0, cos(angle) * reach], times, [linear, settle])
            animate(spark, "transform.translation.y", [0, 0, sin(angle) * reach], times, [linear, settle])
        }
    }

    /// `times` are fractions of the whole animation; the last value holds until the end.
    private static func animate(_ layer: CALayer, _ keyPath: String, _ values: [Double],
                                _ times: [Double], _ easing: [CAMediaTimingFunction]? = nil) {
        let animation = CAKeyframeAnimation(keyPath: keyPath)
        let holds = times.last! < 1
        animation.values = holds ? values + [values.last!] : values
        animation.keyTimes = (holds ? times + [1] : times).map { NSNumber(value: $0) }
        animation.timingFunctions = easing.map { holds ? $0 + [linear] : $0 }
        animation.duration = duration
        layer.add(animation, forKey: keyPath)
    }

    private static func centered(_ size: CGFloat) -> CGRect {
        CGRect(x: (side - size) / 2, y: (side - size) / 2, width: size, height: size)
    }

    /// Layers created by hand default to 1x and would look blurry on Retina displays.
    private static func setScale(_ scale: CGFloat, on layer: CALayer) {
        layer.contentsScale = scale
        layer.mask?.contentsScale = scale
        layer.sublayers?.forEach { setScale(scale, on: $0) }
    }
}

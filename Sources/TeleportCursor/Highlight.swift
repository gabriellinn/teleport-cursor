import AppKit

/// Ring that closes in around the cursor to show where it landed.
final class Highlight {
    private var panel: NSPanel?

    func show(at point: CGPoint) {
        panel?.orderOut(nil)
        // Quartz measures y from the top down; AppKit, from the bottom up on the primary screen.
        guard let primary = NSScreen.screens.first else { return }
        let side: CGFloat = 140
        let frame = NSRect(x: point.x - side / 2,
                           y: primary.frame.height - point.y - side / 2,
                           width: side, height: side)
        let newPanel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                               backing: .buffered, defer: false)
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = false
        newPanel.ignoresMouseEvents = true
        newPanel.isReleasedWhenClosed = false
        newPanel.level = .screenSaver
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]

        let view = NSView(frame: NSRect(origin: .zero, size: frame.size))
        view.wantsLayer = true
        let ring = CAShapeLayer()
        ring.frame = view.bounds
        ring.path = CGPath(ellipseIn: view.bounds.insetBy(dx: 6, dy: 6), transform: nil)
        ring.fillColor = NSColor.controlAccentColor.withAlphaComponent(0.2).cgColor
        ring.strokeColor = NSColor.controlAccentColor.cgColor
        ring.lineWidth = 5
        ring.opacity = 0
        view.layer?.addSublayer(ring)
        newPanel.contentView = view
        panel = newPanel
        newPanel.orderFrontRegardless()

        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            newPanel.orderOut(nil)
            if self?.panel === newPanel { self?.panel = nil }
        }
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0
        let group = CAAnimationGroup()
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            group.animations = [fade]
        } else {
            let scale = CABasicAnimation(keyPath: "transform.scale")
            scale.fromValue = 1
            scale.toValue = 0.2
            group.animations = [scale, fade]
        }
        group.duration = 0.5
        group.timingFunction = CAMediaTimingFunction(name: .easeIn)
        ring.add(group, forKey: "arrival")
        CATransaction.commit()
    }
}

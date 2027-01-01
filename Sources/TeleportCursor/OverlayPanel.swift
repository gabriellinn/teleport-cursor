import AppKit

/// A transparent panel that floats above everything and lets clicks through.
final class OverlayPanel: NSPanel {
    let canvas = CALayer()

    /// `quartzFrame` measures y from the top down, like the cursor and the displays.
    init(quartzFrame: CGRect) {
        super.init(contentRect: Self.appKitFrame(quartzFrame),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        level = .screenSaver
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]

        let view = NSView(frame: NSRect(origin: .zero, size: quartzFrame.size))
        view.wantsLayer = true
        contentView = view
        canvas.frame = view.bounds
        view.layer?.addSublayer(canvas)
    }

    func move(toQuartz frame: CGRect) {
        setFrame(Self.appKitFrame(frame), display: false)
    }

    /// AppKit measures y from the bottom up on the primary screen.
    private static func appKitFrame(_ frame: CGRect) -> NSRect {
        let height = NSScreen.screens.first?.frame.height ?? 0
        return NSRect(x: frame.minX, y: height - frame.maxY, width: frame.width, height: frame.height)
    }
}

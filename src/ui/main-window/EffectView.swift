@available(macOS 26.0, *)
class LiquidGlassEffectView: NSGlassEffectView, EffectView {
    convenience init(_: Int?) {
        self.init()
        style = .regular
        cornerRadius = Appearance.windowCornerRadius
    }

    /// hosting content in the glass' contentView (instead of as sibling subviews) lets AppKit keep it
    /// legible as the glass tints itself light or dark to match whatever is behind the panel
    func setContent(_ view: NSView) {
        contentView = view
    }
}

protocol EffectView: NSView {
    func setContent(_ view: NSView)
}

func makeAppropriateEffectView() -> EffectView {
    LiquidGlassEffectView(nil)
}

/// A borderless panel that shows its content in liquid glass.
///
/// Glass in a key window draws its own drop shadow outside its shape. A window exactly the glass' size cuts that
/// shadow off at its rectangle, leaving gray square corners. So the window is clear, has no window shadow of its
/// own, and is a canvas outset by `shadowMargin` on every side. The glass spans the canvas' width, hangs from its
/// top, and is never taller than it. Clicks on the clear parts of the window reach the windows below, so a canvas
/// taller than the glass lets the glass change height without the window moving or resizing.
///
/// `setGlassFrame` makes the canvas the glass' own frame. `setCanvas` with `setGlassHeight` leaves room to grow.
class GlassPanel: NSPanel {
    /// on macOS 27 the shadow reaches ~27pt above the glass, ~35pt beside it and ~44pt below it
    private static let shadowMargin = CGFloat(48)
    private var glass: NSView?
    private var spring = Spring(response: 0.18, dampingRatio: 0.8)
    private lazy var springLink = makeSpringLink()
    /// the instant the spring's position and velocity describe
    private var springTime = CFTimeInterval(0)
    /// the glass never draws shorter than this, even while its spring overshoots a lower target
    var minGlassHeight = CGFloat(0)

    override init(contentRect: NSRect, styleMask style: NSWindow.StyleMask, backing backingStoreType: NSWindow.BackingStoreType, defer flag: Bool) {
        super.init(contentRect: contentRect, styleMask: style, backing: backingStoreType, defer: flag)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        contentView = NSView()
    }

    /// shows `view` as the panel's glass, replacing the previous one
    func setGlass(_ view: NSView) {
        glass?.removeFromSuperview()
        glass = view
        contentView!.addSubview(view)
        layoutGlass()
    }

    /// the area the glass may cover, in screen coordinates
    func setCanvas(_ rect: NSRect) {
        setFrame(rect.insetBy(dx: -Self.shadowMargin, dy: -Self.shadowMargin), display: false)
        layoutGlass()
    }

    /// springs the glass from its current height and velocity while the window is on screen; otherwise it takes `height` at once
    func setGlassHeight(_ height: CGFloat) {
        spring.target = height
        guard isVisible, !spring.isSettled else { return settle() }
        guard springLink.isPaused else { return }
        springTime = CACurrentMediaTime()
        springLink.isPaused = false
    }

    func setGlassFrame(_ rect: NSRect) {
        stopSpring(at: rect.height)
        setCanvas(rect)
    }

    /// stops the spring after the window is gone, so its last visible frame isn't a jump to the target
    override func orderOut(_ sender: Any?) {
        super.orderOut(sender)
        settle()
    }

    private func makeSpringLink() -> CADisplayLink {
        let link = displayLink(target: self, selector: #selector(stepSpring))
        link.add(to: .main, forMode: .common)
        link.isPaused = true
        return link
    }

    private func settle() {
        stopSpring(at: spring.target)
        layoutGlass()
    }

    private func stopSpring(at height: CGFloat) {
        springLink.isPaused = true
        spring.snap(to: height)
    }

    private func layoutGlass() {
        guard let glass, let contentView else { return }
        let canvas = contentView.bounds.insetBy(dx: Self.shadowMargin, dy: Self.shadowMargin)
        guard !canvas.isNull else { return }
        let height = min(max(spring.position, minGlassHeight), canvas.height)
        // Auto Layout rounds the glass' content view, and so any clip on it, to device pixels; the glass must match
        glass.frame = backingAlignedRect(NSRect(x: canvas.minX, y: canvas.maxY - height, width: canvas.width, height: height), options: .alignAllEdgesNearest)
    }

    /// positions the spring for when this frame reaches the screen, so the motion keeps time with the display
    @objc private func stepSpring(_ link: CADisplayLink) {
        spring.advance(link.targetTimestamp - springTime)
        springTime = link.targetTimestamp
        caTransaction {
            spring.isSettled ? settle() : layoutGlass()
            // the glass pins its content with Auto Layout, which AppKit runs after this transaction has committed;
            // laying it out here commits the content, and any clip on it, with the glass' frame
            glass?.layoutSubtreeIfNeeded()
        }
    }
}

@available(macOS 26.0, *)
class LiquidGlassEffectView: NSGlassEffectView, EffectView {
    convenience init(_: Int?) {
        self.init()
        style = .regular
        updateAppearance()
    }

    func updateAppearance() {
        cornerRadius = Appearance.windowCornerRadius
    }

    /// hosting content in the glass' contentView (instead of as sibling subviews) lets AppKit keep it
    /// legible as the glass tints itself light or dark to match whatever is behind the panel
    func setContent(_ view: NSView) {
        contentView = view
    }
}

protocol EffectView: NSView {
    func updateAppearance()
    func setContent(_ view: NSView)
}

func makeAppropriateEffectView() -> EffectView {
    LiquidGlassEffectView(nil)
}

/// A borderless panel that shows its content in liquid glass.
///
/// Glass in a key window draws its own drop shadow outside its shape. A window exactly the glass' size cuts that
/// shadow off at its rectangle, leaving gray square corners. So the window is clear, has no window shadow of its
/// own, and is larger than the glass by `shadowMargin` on every side. Size and place it through the glass:
/// `setGlassSize`, `setGlassOrigin` and `glassFrame`.
class GlassPanel: NSPanel {
    /// on macOS 27 the shadow reaches ~27pt above the glass, ~35pt beside it and ~44pt below it
    private static let shadowMargin = CGFloat(48)
    private let holder = NSView(frame: .zero)
    private var glass: NSView?

    override init(contentRect: NSRect, styleMask style: NSWindow.StyleMask, backing backingStoreType: NSWindow.BackingStoreType, defer flag: Bool) {
        super.init(contentRect: contentRect, styleMask: style, backing: backingStoreType, defer: flag)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        contentView = holder
    }

    /// the glass' frame in screen coordinates
    var glassFrame: NSRect {
        frame.insetBy(dx: Self.shadowMargin, dy: Self.shadowMargin)
    }

    /// shows `view` as the panel's glass, replacing the previous one
    func setGlass(_ view: NSView) {
        glass?.removeFromSuperview()
        glass = view
        view.frame.origin = NSPoint(x: Self.shadowMargin, y: Self.shadowMargin)
        holder.addSubview(view)
    }

    func setGlassSize(_ size: NSSize) {
        setContentSize(NSSize(width: size.width + Self.shadowMargin * 2, height: size.height + Self.shadowMargin * 2))
        glass?.frame = NSRect(origin: NSPoint(x: Self.shadowMargin, y: Self.shadowMargin), size: size)
    }

    func setGlassOrigin(_ origin: NSPoint) {
        setFrameOrigin(NSPoint(x: origin.x - Self.shadowMargin, y: origin.y - Self.shadowMargin))
    }
}

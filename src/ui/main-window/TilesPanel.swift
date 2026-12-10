import Cocoa

class TilesPanel: GlassPanel {
    override var canBecomeKey: Bool { true }
    static var maxPossibleAppIconSize = NSSize.zero
    static var shared: TilesPanel!
    private var frozenTopCenter: NSPoint?
    private var highWaterHeight: CGFloat = 0

    convenience init() {
        self.init(contentRect: .zero, styleMask: .nonactivatingPanel, backing: .buffered, defer: false)
        delegate = self
        isFloatingPanel = true
        animationBehavior = .none
        hidesOnDeactivate = false
        titleVisibility = .hidden
        TilesView.initialize()
        setGlass(TilesView.contentView)
        // triggering PowerUps before or during Space transition animation brings the window on the Space post-transition
        collectionBehavior = .canJoinAllSpaces
        // 2nd highest level possible; this allows the app to go on top of context menus
        // highest level is .screenSaver but makes drag and drop on top the main window impossible
        level = .popUpMenu
        // helps filter out this window from the thumbnails
        setAccessibilitySubrole(.unknown)
        // for VoiceOver
        setAccessibilityLabel(App.name)
        updateAppearance()
        Self.shared = self
    }

    func updateAppearance() {
        appearance = NSAppearance(named: Appearance.currentTheme == .dark ? .vibrantDark : .vibrantLight)
    }

    func updateContents(_ preservedScrollOrigin: CGPoint?) {
        caTransaction {
            TilesView.updateItemsAndLayout(preservedScrollOrigin)
            guard App.appIsBeingUsed else { return }
            repositionOrFreeze(TilesView.contentView.frame.size)
        }
        // prevent further AppKit work
        TilesView.clearNeedsLayout()
    }

    private func repositionOrFreeze(_ size: NSSize) {
        guard TilesView.isSearchModeOn else {
            centerOnPreferredScreen(size)
            resetFrozenPosition()
            return
        }
        if size.height > highWaterHeight {
            let frame = centerOnPreferredScreen(size)
            highWaterHeight = size.height
            frozenTopCenter = NSPoint(x: frame.midX, y: frame.maxY)
        } else if let topCenter = frozenTopCenter {
            setGlassFrame(NSRect(x: topCenter.x - size.width * 0.5, y: topCenter.y - size.height, width: size.width, height: size.height))
        }
    }

    @discardableResult
    private func centerOnPreferredScreen(_ size: NSSize) -> NSRect {
        let frame = NSRect(origin: NSScreen.preferred.centeredOrigin(size), size: size)
        setGlassFrame(frame)
        return frame
    }

    func resetFrozenPosition() {
        frozenTopCenter = nil
        highWaterHeight = 0
    }

    override func orderOut(_ sender: Any?) {
        TilesView.clearNeedsLayout()
        if Preferences.fadeOutAnimation {
            NSAnimationContext.runAnimationGroup(
                { _ in animator().alphaValue = 0 },
                completionHandler: { super.orderOut(sender) }
            )
        } else {
            // orderOut requires WindowServer. Let's hide before calling it, in case it lags
            alphaValue = 0
            super.orderOut(sender)
        }
    }

    func show() {
        updateAppearance()
        alphaValue = 1
        makeKeyAndOrderFront(nil)
        ContextMenuEvents.toggle(true)
        CursorEvents.toggle(true)
        DispatchQueue.main.async { TilesView.scrollView.flashScrollers() }
    }

    static func maxThumbnailsWidth(_ screen: NSScreen = NSScreen.preferred) -> CGFloat {
        if let readableWidth = TilesView.layoutCache.comfortableReadabilityWidth {
            return (
                min(
                    screen.frame.width * Appearance.maxWidthOnScreen,
                    readableWidth + Appearance.intraCellPadding * 2 + Appearance.appIconLabelSpacing + Appearance.iconSize
                    // widthOfLongestTitle + Appearance.intraCellPadding * 2 + Appearance.appIconLabelSpacing + Appearance.iconSize
                ) - Appearance.windowPadding * 2
            ).rounded()
        }
        return (screen.frame.width * Appearance.maxWidthOnScreen - Appearance.windowPadding * 2).rounded()
    }

    static func maxThumbnailsHeight(_ screen: NSScreen = NSScreen.preferred) -> CGFloat {
        return (screen.frame.height * Appearance.maxHeightOnScreen - Appearance.windowPadding * 2).rounded()
    }

    static func updateMaxPossibleAppIconSize() {
        let size = TileView.iconSize()
        let maxScaleFactor = NSScreen.screens.map { $0.backingScaleFactor }.max() ?? 1
        maxPossibleAppIconSize = NSSize(width: (size.width * maxScaleFactor).rounded(), height: (size.height * maxScaleFactor).rounded())
    }
}

extension TilesPanel: NSWindowDelegate {
    func windowDidResignKey(_ notification: Notification) {
        // other windows can steal key focus from PowerUps; we make sure that if it's active, if keeps key focus
        // dispatching to the main queue is necessary to introduce a delay in scheduling the makeKey; otherwise it is ignored
        DispatchQueue.main.async {
            if App.appIsBeingUsed {
                TilesPanel.shared.makeKeyAndOrderFront(nil)
            }
            MainMenu.toggle(true)
        }
    }

    func windowDidBecomeKey(_ notification: Notification) {
        // we toggle the mainMenu off when showing the main window
        // this avoids command+q from quitting PowerUps itself, or command+p from printing
        DispatchQueue.main.async {
            MainMenu.toggle(false)
            if TilesView.isSearchEditing {
                MainMenu.toggleEditMenu(true)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            Applications.manuallyRefreshAllWindows()
        }
    }
}

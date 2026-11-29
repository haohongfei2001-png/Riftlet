import AppKit
import QuartzCore
import RiftletCapture

private enum TrayAction: Equatable {
    case expand, capture(ScreenshotMode), cancel(UUID), unassigned
}

private extension ScreenshotMode {
    var traySymbol: String {
        switch self {
        case .window: return "macwindow"
        case .region: return "viewfinder"
        case .fullScreen: return "display"
        }
    }

    var trayName: String {
        switch self {
        case .window: return ProductCopy.text("窗口截图", "Window Screenshot")
        case .region: return ProductCopy.text("区域截图", "Region Screenshot")
        case .fullScreen: return ProductCopy.text("全屏截图", "Full Screen Screenshot")
        }
    }
}

private final class TrayButton: NSButton {
    private static let motionKey = "rift.tray.morph"
    private(set) var assignment: TrayAction = .unassigned
    private(set) var screenFrame = CGRect.zero
    private var revision = 0
    private var pressedRevision: Int?
    private var glyph: NSImage?
    private var palette: RiftTrayGlassPalette?
    private var unit: CGFloat = 1
    private var symbol = ""
    private var isRetiring = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        title = ""
        isBordered = false
        setButtonType(.momentaryChange)
        setAccessibilityRole(.button)
        isHidden = true
    }

    required init?(coder: NSCoder) { nil }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    var canAct: Bool {
        guard !isHidden, !isRetiring, isEnabled,
              pressedRevision == nil || pressedRevision == revision else { return false }
        if case .cancel = assignment { return true }
        return layer?.animation(forKey: Self.motionKey) == nil
    }

    override func mouseDown(with event: NSEvent) {
        guard canAct else { return }
        pressedRevision = revision
        defer { pressedRevision = nil }
        super.mouseDown(with: event)
    }

    override func accessibilityPerformPress() -> Bool {
        guard canAct, window?.isVisible == true, let action else { return false }
        return sendAction(action, to: target)
    }

    func assign(_ action: TrayAction, title: String, symbol: String) {
        if assignment != action || toolTip != title { revision += 1 }
        assignment = action
        isRetiring = false
        isEnabled = action != .unassigned
        setAccessibilityHidden(false)
        setAccessibilityLabel(title)
        toolTip = title
        if self.symbol != symbol {
            self.symbol = symbol
            glyph = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            needsDisplay = true
        }
    }

    func apply(_ palette: RiftTrayGlassPalette, unit: CGFloat) {
        self.palette = palette
        self.unit = unit
        needsDisplay = true
    }

    private var radius: CGFloat { min(unit * 12, min(bounds.width, bounds.height) / 2) }

    override func draw(_ dirtyRect: NSRect) {
        guard let palette else { return }
        let center = RiftTrayKeyDrawing.drawFace(palette: palette, bounds: bounds, unit: unit,
            scale: window?.backingScaleFactor ?? 1, isFlipped: isFlipped, highlighted: cell?.isHighlighted == true)
        if assignment == .expand {
            RiftTrayKeyDrawing.drawCamera(palette: palette, bounds: bounds, unit: unit, centerY: center, isFlipped: isFlipped)
            return
        }
        let configuration = NSImage.SymbolConfiguration(pointSize: 24, weight: .medium)
            .applying(.init(paletteColors: [palette.ink]))
        guard let image = glyph?.withSymbolConfiguration(configuration), image.size.width > 0, image.size.height > 0 else { return }
        let glyphWidth = min(bounds.width * 0.52, 23 * unit)
        let factor = min(glyphWidth / image.size.width, bounds.height * 0.6 / image.size.height)
        let size = CGSize(width: image.size.width * factor, height: image.size.height * factor)
        let rect = CGRect(x: bounds.midX - size.width / 2, y: center - size.height / 2,
                          width: size.width, height: size.height)
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: isEnabled ? 1 : 0.45,
                   respectFlipped: true, hints: nil)
    }

    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
    }

    override func layout() {
        super.layout()
        guard let layer else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.shadowColor = NSColor(srgbRed: 0.18, green: 0.16, blue: 0.29, alpha: 1).cgColor
        layer.shadowOpacity = 0.15
        layer.shadowOffset = CGSize(width: 0, height: -1.8 * unit)
        layer.shadowRadius = 2.4 * unit
        layer.shadowPath = CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil)
        CATransaction.commit()
    }

    /// The parent panel already has its new frame when update() runs. Retain
    /// the previous screen-space target and add its live presentation offset.
    var visibleScreenFrame: CGRect? {
        guard !isHidden, !screenFrame.isEmpty else { return nil }
        guard let layer, layer.animation(forKey: Self.motionKey) != nil, let visible = layer.presentation() else { return screenFrame }
        return CGRect(x: screenFrame.minX + visible.frame.minX - layer.frame.minX,
                      y: screenFrame.minY + visible.frame.minY - layer.frame.minY,
                      width: visible.frame.width, height: visible.frame.height)
    }

    func move(to target: CGRect, in surface: CGRect, from source: CGRect?, reduceMotion: Bool,
              retiring: Bool = false) {
        let wasHidden = isHidden
        let changed = screenFrame != target
        if changed || wasHidden || retiring { revision += 1 }
        screenFrame = target
        frame = target.offsetBy(dx: -surface.minX, dy: -surface.minY)
        isHidden = false
        if retiring {
            isRetiring = true
            isEnabled = false
            toolTip = nil
            setAccessibilityHidden(true)
        }
        guard let layer, !reduceMotion, let source, !source.isEmpty, !target.isEmpty,
              abs(source.midX - target.midX) <= surface.width,
              abs(source.midY - target.midY) <= max(surface.width, surface.height) else {
            if reduceMotion || changed || wasHidden { layer?.removeAnimation(forKey: Self.motionKey) }
            if retiring { hide() }
            return
        }
        let transform = CABasicAnimation(keyPath: "transform")
        var start = CATransform3DMakeScale(source.width / target.width, source.height / target.height, 1)
        let anchor = layer.anchorPoint
        start.m41 = source.minX - target.minX + (source.width - target.width) * anchor.x
        start.m42 = source.minY - target.minY + (source.height - target.height) * anchor.y
        transform.fromValue = NSValue(caTransform3D: start)
        transform.toValue = NSValue(caTransform3D: CATransform3DIdentity)

        let opacity = CABasicAnimation(keyPath: "opacity")
        opacity.fromValue = wasHidden ? 0 : (layer.presentation()?.opacity ?? 1)
        opacity.toValue = retiring ? 0 : 1
        let motion = CAAnimationGroup()
        motion.animations = [transform, opacity]
        motion.duration = 0.18
        motion.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)

        let owner = revision
        CATransaction.begin()
        if retiring {
            CATransaction.setCompletionBlock { [weak self] in
                Task { @MainActor [weak self] in
                    guard let self, self.isRetiring, self.revision == owner else { return }
                    self.hide()
                }
            }
        }
        layer.add(motion, forKey: Self.motionKey)
        CATransaction.commit()
    }

    func hide() {
        revision += 1
        layer?.removeAnimation(forKey: Self.motionKey)
        isHidden = true
        isRetiring = false
        screenFrame = .zero
    }

    func finishRetirementIfNeeded(reduceMotion: Bool) {
        if isRetiring && (reduceMotion || layer?.animation(forKey: Self.motionKey) == nil) { hide() }
    }
}

/// One passive cover belongs to the tray, not to the default key. Its
/// presentation position is the starting point for a rapid mode change.
private final class TrayCancelCoverView: NSView {
    private let plate = CALayer()
    private let mark = CAShapeLayer()
    private var palette: RiftTrayGlassPalette?
    private var target: CGRect?
    private static let slideKey = "rift.tray.cancel.slide"

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        plate.name = "rift.tray.cancel.cover"
        plate.addSublayer(mark)
        layer?.addSublayer(plate)
        plate.isHidden = true
        setAccessibilityHidden(true)
    }

    required init?(coder: NSCoder) { nil }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func apply(_ palette: RiftTrayGlassPalette, unit: CGFloat) {
        self.palette = palette
        paint(unit: unit)
    }

    func present(over key: CGRect?, unit: CGFloat, reduceMotion: Bool) {
        guard let key, !key.isEmpty else {
            plate.removeAllAnimations()
            plate.isHidden = true
            target = nil
            return
        }
        let inset = min(max(1, 2 * unit), min(key.width, key.height) / 4)
        let next = key.insetBy(dx: inset, dy: inset)
        if target == next {
            if reduceMotion { plate.removeAllAnimations() }
            paint(unit: unit)
            return
        }
        let start = target == nil ? nil : (plate.presentation()?.position ?? plate.position)
        target = next
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        plate.frame = next
        plate.isHidden = false
        paint(unit: unit)
        CATransaction.commit()
        plate.removeAnimation(forKey: Self.slideKey)
        if !reduceMotion {
            let slide = CABasicAnimation(keyPath: "position")
            let origin = start ?? CGPoint(x: next.midX - next.width * 0.65, y: next.midY)
            slide.fromValue = NSValue(point: origin)
            slide.toValue = NSValue(point: plate.position)
            slide.duration = 0.10
            slide.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            plate.add(slide, forKey: Self.slideKey)
        }
    }

    private func paint(unit: CGFloat) {
        guard let palette, let target else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        plate.cornerRadius = min(10 * unit, min(target.width, target.height) / 2)
        plate.backgroundColor = palette.key.withAlphaComponent(1).cgColor
        plate.borderColor = palette.keyRim.cgColor
        plate.borderWidth = 1 / max(1, window?.backingScaleFactor ?? 1)
        mark.frame = plate.bounds
        let center = CGPoint(x: plate.bounds.midX, y: plate.bounds.midY)
        let arm = min(plate.bounds.width, plate.bounds.height) * 0.16
        let cross = CGMutablePath()
        cross.move(to: CGPoint(x: center.x - arm, y: center.y - arm))
        cross.addLine(to: CGPoint(x: center.x + arm, y: center.y + arm))
        cross.move(to: CGPoint(x: center.x + arm, y: center.y - arm))
        cross.addLine(to: CGPoint(x: center.x - arm, y: center.y + arm))
        mark.path = cross
        mark.strokeColor = palette.ink.cgColor
        mark.lineWidth = max(1.5, 2.4 * unit)
        mark.lineCap = .round
        CATransaction.commit()
    }
}

/// The original screenshot records and event routes are owned by the panel.
/// This view owns the tray glass and its terminal capture item.
final class RiftTraySurfaceView: NSView {
    var onToggle: (() -> Void)?
    var onCapture: ((ScreenshotMode) -> Void)?
    var onCancelCapture: ((UUID) -> Void)?
    var onScroll: ((NSEvent) -> Void)?

    private let glass = RiftTrayGlass(frame: .zero)
    private let captureKey = TrayButton(frame: .zero)
    private let cancelCover = TrayCancelCoverView(frame: .zero)
    private let favorites = (0..<3).map { _ in TrayButton(frame: .zero) }
    private var showingMenu = false
    private var sessionID: UUID?
    private var activeMode: ScreenshotMode?
    private var preferredSlot: Int?
    private var favoriteModes: [ScreenshotMode?] = []
    private var reduceMotion = false
    private var defaultMode: ScreenshotMode = .window
    private var colors = RiftTrayColors.system
    private var transparency: Double?
    private var cameraColor: String?
    private var displayObserver: NSObjectProtocol?

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        addSubview(glass)
        for button in favorites + [captureKey] {
            button.target = self
            button.action = #selector(press(_:))
            addSubview(button)
        }
        cancelCover.frame = bounds
        addSubview(cancelCover, positioned: .above, relativeTo: nil)
        setAccessibilityRole(.group)
        setAccessibilityLabel(ProductCopy.text("截图托盘", "Screenshot Tray"))
    }
    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        glass.frame = bounds
        cancelCover.frame = bounds
        updateCancelCover()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NSWorkspace.shared.notificationCenter
        if let displayObserver { center.removeObserver(displayObserver); self.displayObserver = nil }
        if window != nil {
            displayObserver = center.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
                                                  object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.applyPalette(); self?.updateCancelCover() }
            }
        }
    }

    deinit {
        if let displayObserver { NSWorkspace.shared.notificationCenter.removeObserver(displayObserver) }
    }

    func setAppearance(colors: RiftTrayColors, transparency: Double?, cameraColor: String?) {
        self.colors = colors
        self.transparency = transparency
        self.cameraColor = cameraColor
        applyPalette()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyPalette()
    }

    private func applyPalette() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let palette = RiftTrayGlassPalette(colors: colors, appearance: effectiveAppearance, clearGlass: glass.usesClearGlass,
                                              transparency: transparency, cameraBodyColor: cameraColor)
            glass.apply(palette)
            for button in favorites + [captureKey] {
                button.apply(palette, unit: bounds.width / 246)
            }
            cancelCover.apply(palette, unit: bounds.width / 246)
        }
    }

    func setCaptureSession(_ id: UUID?, mode: ScreenshotMode?, reduceMotion: Bool) {
        sessionID = id
        activeMode = id == nil ? nil : mode
        self.reduceMotion = reduceMotion
        if id == nil { preferredSlot = nil }
        assignKeys()
        updateCancelCover()
    }

    private var keys: [TrayButton] { favorites + [captureKey] }

    private var modes: [ScreenshotMode?] {
        (0..<3).map { favoriteModes.indices.contains($0) ? favoriteModes[$0] : nil } + [defaultMode]
    }

    private var cancelSlot: Int? {
        guard sessionID != nil else { return nil }
        guard showingMenu else { return 3 }
        if let preferredSlot, modes.indices.contains(preferredSlot), modes[preferredSlot] == activeMode {
            return preferredSlot
        }
        if activeMode == defaultMode { return 3 }
        return modes.firstIndex { $0 != nil && $0 == activeMode } ?? 3
    }

    private func assignKeys() {
        for (i, button) in keys.enumerated() {
            if i == cancelSlot, let sessionID {
                button.identifier = .init("tray.capture.cancel")
                button.assign(.cancel(sessionID), title: ProductCopy.text("取消当前截图", "Cancel Current Capture"),
                              symbol: modes[i]?.traySymbol ?? defaultMode.traySymbol)
            } else if i == 3 && !showingMenu {
                button.identifier = .init("tray.capture.expand")
                button.assign(.expand, title: ProductCopy.text("展开截图方式", "Show Capture Modes"), symbol: "camera")
            } else if i == 3 {
                button.identifier = .init("tray.capture.default")
                button.assign(.capture(defaultMode), title: ProductCopy.text("默认截图，", "Default Capture, ") + defaultMode.trayName, symbol: defaultMode.traySymbol)
            } else if showingMenu {
                let mode = modes[i]
                button.identifier = .init("tray.capture.favorite." + String(i + 1))
                button.assign(mode.map(TrayAction.capture) ?? .unassigned,
                              title: ProductCopy.text("常用截图 \(i + 1)，", "Favorite \(i + 1), ") + (mode?.trayName ?? ProductCopy.text("未设置", "Not Set")), symbol: mode?.traySymbol ?? "minus")
            }
        }
    }

    private func updateCancelCover() {
        if cancelCover.frame != bounds { cancelCover.frame = bounds }
        let button = cancelSlot.map { keys[$0] }
        cancelCover.present(over: button.flatMap { $0.isHidden ? nil : $0.frame },
                            unit: bounds.width / 246,
                            reduceMotion: reduceMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
    }

    func update(layout: RiftLayoutResult, colors: RiftTrayColors, transparency: Double? = nil, cameraColor: String? = nil, defaultMode: ScreenshotMode, favoriteModes: [ScreenshotMode?],
                reduceMotion: Bool) {
        setAppearance(colors: colors, transparency: transparency, cameraColor: cameraColor)
        self.defaultMode = defaultMode
        self.favoriteModes = favoriteModes
        self.reduceMotion = reduceMotion
        let wasOpen = showingMenu
        showingMenu = !layout.captureMenuFrame.isEmpty
        let oldCapture = captureKey.visibleScreenFrame
        let surface = layout.surfaceFrame
        assignKeys()
        if showingMenu {
            let menu = layout.captureMenuFrame
            let gap = min(4 * surface.width / 246, menu.width / 32)
            let width = (menu.width - 3 * gap) / 4
            let order = favorites + [captureKey]
            for (i, button) in order.enumerated() {
                let target = CGRect(x: menu.minX + CGFloat(i) * (width + gap), y: menu.minY, width: width, height: menu.height)
                let source: CGRect? = !wasOpen ? (button.visibleScreenFrame ?? oldCapture) :
                    (button.screenFrame != target ? button.visibleScreenFrame : nil)
                button.move(to: target, in: surface, from: source, reduceMotion: reduceMotion)
            }
            let enabled = order.filter(\.isEnabled)
            for (i, button) in enabled.enumerated() { button.nextKeyView = enabled[(i + 1) % enabled.count] }
            updateCancelCover()
            return
        }
        let slot = layout.captureSlot
        if slot.isEmpty {
            for button in keys { button.hide() }
            updateCancelCover()
            return
        }
        let source = wasOpen || captureKey.screenFrame != slot ? oldCapture : nil
        captureKey.move(to: slot, in: surface, from: source, reduceMotion: reduceMotion)
        for button in favorites {
            if wasOpen {
                button.move(to: slot, in: surface, from: button.visibleScreenFrame,
                            reduceMotion: reduceMotion, retiring: true)
            } else {
                button.finishRetirementIfNeeded(reduceMotion: reduceMotion)
            }
        }
        updateCancelCover()
    }

    @objc private func press(_ button: TrayButton) {
        guard button.canAct else { return }
        switch button.assignment {
        case .expand: onToggle?()
        case .capture(let mode):
            preferredSlot = keys.firstIndex { $0 === button }
            onCapture?(mode)
            if sessionID != nil { assignKeys(); updateCancelCover() }
            else { preferredSlot = nil }
        case .cancel(let owner): onCancelCapture?(owner)
        case .unassigned: break
        }
    }

    override func cancelOperation(_ sender: Any?) {
        if let sessionID { onCancelCapture?(sessionID) }
        else if showingMenu { onToggle?() }
    }
    override func scrollWheel(with event: NSEvent) { onScroll?(event) }
}

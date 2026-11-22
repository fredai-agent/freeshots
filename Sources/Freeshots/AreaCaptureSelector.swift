import AppKit
import FreeshotsCore

@MainActor protocol AreaCaptureSelecting { func select() async -> AreaCaptureTarget? }

@MainActor
final class CaptureSelectionPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    init(frame: CGRect) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false; backgroundColor = .clear; hasShadow = false
        level = .screenSaver
        sharingType = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
    }
}

@MainActor
final class AreaCaptureSelector: AreaCaptureSelecting {
    private let displays: () -> [DisplayCaptureSnapshot]
    private let present: (AreaCaptureSelector) -> Void
    private var continuation: CheckedContinuation<AreaCaptureTarget?, Never>?
    private var panel: CaptureSelectionPanel?
    var isSelecting: Bool { continuation != nil }

    init(displays: @escaping () -> [DisplayCaptureSnapshot], present: @escaping (AreaCaptureSelector) -> Void = { $0.showPanel() }) {
        self.displays = displays; self.present = present
    }
    static func desktopRect(from appKitRect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: appKitRect.minX, y: primaryHeight - appKitRect.maxY, width: appKitRect.width, height: appKitRect.height)
    }
    func select() async -> AreaCaptureTarget? {
        guard !isSelecting else { return nil }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                self.continuation = continuation
                if Task.isCancelled { cancel() } else { present(self) }
            }
        } onCancel: { Task { @MainActor in self.cancel() } }
    }
    private static var reviewSelector: AreaCaptureSelector?
    static func reviewView(adjustable: Bool = true) -> NSView {
        let selector = AreaCaptureSelector(displays:{[.init(uuid:"review",bounds:CGRect(x:0,y:0,width:640,height:400),scale:2,rotation:0)]})
        reviewSelector = selector
        let view = AreaSelectionView(frame:CGRect(x:0,y:0,width:640,height:400),origin:.zero,primaryHeight:400,selector:selector)
        view.setReviewSelection(CGRect(x:80,y:80,width:400,height:220),adjustable:adjustable)
        return view
    }
    func pixelSize(for desktopRect: CGRect) -> CGSize? {
        try? AreaRasterLayout(rect:desktopRect,displays:displays()).pixelBounds.size
    }
    func cancel() { finish(nil) }
    func confirm(rect: CGRect) {
        let participating = displays().filter { $0.bounds.intersects(rect) && !$0.bounds.intersection(rect).isEmpty }
        guard rect.width >= 1, rect.height >= 1, !participating.isEmpty else { return }
        finish(.init(rect: rect, displays: participating))
    }
    private func finish(_ target: AreaCaptureTarget?) {
        let continuation = continuation
        self.continuation = nil
        panel?.orderOut(nil); panel?.close(); panel = nil
        continuation?.resume(returning: target)
    }
    fileprivate func showPanel() {
        guard let first = NSScreen.screens.first else { cancel(); return }
        let frame = NSScreen.screens.dropFirst().reduce(first.frame) { $0.union($1.frame) }
        let panel = CaptureSelectionPanel(frame: frame)
        let view = AreaSelectionView(frame: CGRect(origin: .zero, size: frame.size), origin: frame.origin,
            primaryHeight: first.frame.height, selector: self)
        panel.contentView = view
        panel.orderFrontRegardless(); panel.makeKey(); panel.makeFirstResponder(view)
        self.panel = panel
    }
}

@MainActor
final class AreaSelectionView: NSView {
    private let origin: CGPoint
    private let primaryHeight: CGFloat
    private weak var selector: AreaCaptureSelector?
    private var selection = CGRect.zero {
        didSet {
            needsDisplay = true
            if selection.isNull || selection.isEmpty { setAccessibilityValue("No area selected") }
            else {
                let rect = AreaCaptureSelector.desktopRect(from:selection.offsetBy(dx:origin.x,dy:origin.y),primaryHeight:primaryHeight)
                setAccessibilityValue("X \(Int(rect.minX)), Y \(Int(rect.minY)), \(Int(rect.width)) by \(Int(rect.height)) points")
            }
            NSAccessibility.post(element:self,notification:.valueChanged)
        }
    }
    private var dragStart = CGPoint.zero
    private var startRect = CGRect.zero
    private var isDragging = false
    private var isAdjusting = false { didSet { needsDisplay = true } }
    private enum DragKind { case create, move, resize(left: Bool, right: Bool, bottom: Bool, top: Bool) }
    private var dragKind = DragKind.create
    override var acceptsFirstResponder: Bool { true }

    init(frame: CGRect, origin: CGPoint, primaryHeight: CGFloat, selector: AreaCaptureSelector) {
        self.origin = origin; self.primaryHeight = primaryHeight; self.selector = selector
        super.init(frame: frame)
        setAccessibilityElement(true); setAccessibilityRole(.group)
        setAccessibilityLabel("Select an area")
        setAccessibilityHelp("Drag and release to capture. Hold Shift when releasing to adjust first. Arrow keys move; Option-arrow resizes; Shift uses larger steps. Return captures; Escape cancels.")
        setAccessibilityCustomActions([
            NSAccessibilityCustomAction(name: "Capture", handler: { [weak self] in self?.confirm(); return true }),
            NSAccessibilityCustomAction(name: "Cancel", handler: { [weak self] in self?.selector?.cancel(); return true })
        ])
    }
    func setReviewSelection(_ rect:CGRect, adjustable:Bool) { selection = rect; isAdjusting = adjustable }
    required init?(coder: NSCoder) { nil }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }
    private var captureButton: CGRect { CGRect(x: max(8, selection.maxX - 96), y: max(8, selection.minY - 40), width: 96, height: 28) }

    override func draw(_ dirtyRect: NSRect) {
        let shade = NSBezierPath(rect: bounds)
        if !selection.isEmpty { shade.append(NSBezierPath(rect: selection)) }
        shade.windingRule = .evenOdd
        NSColor.black.withAlphaComponent(0.28).setFill(); shade.fill()
        guard !selection.isEmpty else {
            drawLabel("Drag to capture · Hold Shift to adjust · Esc to cancel", in: CGRect(x: bounds.midX - 200, y: bounds.midY, width: 400, height: 32)); return
        }
        NSGraphicsContext.saveGraphicsState()
        let edgeShadow = NSShadow()
        edgeShadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
        edgeShadow.shadowBlurRadius = 3
        edgeShadow.shadowOffset = .zero
        edgeShadow.set()
        NSColor.white.setStroke()
        let border = NSBezierPath(rect: selection)
        border.lineWidth = 1
        border.stroke()
        NSGraphicsContext.restoreGraphicsState()
        if isAdjusting {
            for point in [CGPoint(x:selection.minX,y:selection.minY), CGPoint(x:selection.maxX,y:selection.minY), CGPoint(x:selection.minX,y:selection.maxY), CGPoint(x:selection.maxX,y:selection.maxY)] {
                NSColor.white.setFill(); NSBezierPath(rect: CGRect(x:point.x-4,y:point.y-4,width:8,height:8)).fill()
            }
            drawLabel("Capture ↵", in: captureButton)
        }
        let desktop = AreaCaptureSelector.desktopRect(from:selection.offsetBy(dx:origin.x,dy:origin.y),primaryHeight:primaryHeight)
        let size = selector?.pixelSize(for:desktop) ?? .zero
        let hint = isAdjusting ? "Esc to cancel" : "Release to capture"
        let value = "\(Int(size.width)) × \(Int(size.height)) px · \(hint)"
        drawLabel(value, in: CGRect(x: selection.minX, y: min(bounds.maxY - 32, selection.maxY + 8), width: 320, height: 28))
    }
    private func drawLabel(_ text: String, in rect: CGRect) {
        NSColor.black.withAlphaComponent(0.85).setFill(); NSBezierPath(roundedRect: rect, xRadius: 8, yRadius: 8).fill()
        (text as NSString).draw(at: CGPoint(x: rect.minX+8, y: rect.minY+6), withAttributes: [.foregroundColor:NSColor.white,.font:NSFont.systemFont(ofSize:13)])
    }
    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if isAdjusting && !selection.isEmpty && captureButton.contains(point) { confirm(); return }
        isDragging = true
        dragStart = point; startRect = selection
        let left = abs(point.x-selection.minX) <= 8, right = abs(point.x-selection.maxX) <= 8
        let bottom = abs(point.y-selection.minY) <= 8, top = abs(point.y-selection.maxY) <= 8
        if isAdjusting, !selection.isEmpty, selection.insetBy(dx:-8,dy:-8).contains(point), left || right || bottom || top {
            dragKind = .resize(left:left,right:right,bottom:bottom,top:top)
        } else { dragKind = isAdjusting && selection.contains(point) && !selection.isEmpty ? .move : .create }
        if case .create = dragKind { isAdjusting = event.modifierFlags.contains(.shift) }
    }
    override func mouseDragged(with event: NSEvent) {
        guard isDragging else { return }
        let point = convert(event.locationInWindow, from:nil), dx = point.x-dragStart.x, dy = point.y-dragStart.y
        switch dragKind {
        case .create:
            isAdjusting = event.modifierFlags.contains(.shift)
            selection = CGRect(x: min(point.x,dragStart.x), y: min(point.y,dragStart.y), width: abs(dx), height: abs(dy))
        case .move: selection = startRect.offsetBy(dx:dx,dy:dy)
        case .resize(let left,let right,let bottom,let top):
            let x1 = startRect.minX + (left ? dx:0), x2 = startRect.maxX + (right ? dx:0)
            let y1 = startRect.minY + (bottom ? dy:0), y2 = startRect.maxY + (top ? dy:0)
            selection = CGRect(x:min(x1,x2),y:min(y1,y2),width:abs(x2-x1),height:abs(y2-y1))
        }
        selection = selection.intersection(bounds); needsDisplay = true
    }
    override func mouseUp(with event: NSEvent) {
        guard isDragging else { return }
        mouseDragged(with:event)
        isDragging = false
        if !isAdjusting && !selection.isEmpty { confirm() }
    }
    override func flagsChanged(with event:NSEvent) {
        if isDragging, case .create = dragKind { isAdjusting = event.modifierFlags.contains(.shift) }
    }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { selector?.cancel(); return }
        if event.keyCode == 36 { confirm(); return }
        if [123,124,125,126].contains(event.keyCode) { isAdjusting = true }
        if selection.isEmpty, [123,124,125,126].contains(event.keyCode) {
            selection = CGRect(x:bounds.midX-100,y:bounds.midY-60,width:200,height:120)
        }
        let step: CGFloat = event.modifierFlags.contains(.shift) ? 10:1
        let dx: CGFloat = event.keyCode == 123 ? -step : event.keyCode == 124 ? step:0
        let dy: CGFloat = event.keyCode == 125 ? -step : event.keyCode == 126 ? step:0
        if event.modifierFlags.contains(.option) { selection.size.width = max(1, selection.width+dx); selection.size.height = max(1, selection.height+dy) }
        else { selection = selection.offsetBy(dx:dx,dy:dy) }
        selection = selection.intersection(bounds); needsDisplay = true
    }
    private func confirm() {
        let global = selection.offsetBy(dx: origin.x, dy: origin.y)
        selector?.confirm(rect: AreaCaptureSelector.desktopRect(from:global,primaryHeight:primaryHeight))
    }
}

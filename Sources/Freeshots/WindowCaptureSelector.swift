import AppKit
import FreeshotsCore

struct WindowCaptureCandidate {
    let target: WindowCaptureTarget
    let frame: CGRect
    let name: String
}

@MainActor protocol WindowCaptureSelecting { func select() async throws -> WindowCaptureTarget? }

@MainActor final class WindowCaptureSelector: WindowCaptureSelecting {
    private let candidates: () async throws -> [WindowCaptureCandidate]
    private let present: ((WindowCaptureSelector) -> Void)?
    private var continuation: CheckedContinuation<WindowCaptureTarget?, Never>?
    private var panel: CaptureSelectionPanel?
    private var choices: [WindowCaptureCandidate] = []
    init(candidates: @escaping () async throws -> [WindowCaptureCandidate], present: ((WindowCaptureSelector) -> Void)? = nil) {
        self.candidates = candidates; self.present = present
    }
    func select() async throws -> WindowCaptureTarget? {
        guard continuation == nil else { return nil }
        choices = try await candidates()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                self.continuation = continuation
                if Task.isCancelled { cancel() }
                else if let present { present(self) }
                else if choices.isEmpty { cancel() }
                else { showPanel() }
            }
        } onCancel: { Task { @MainActor in self.cancel() } }
    }
    private static var reviewSelector: WindowCaptureSelector?
    static func reviewView() -> NSView {
        let candidate = WindowCaptureCandidate(target:.init(windowID:42,ownerPID:42,ownerLaunchDate:.distantPast),frame:CGRect(x:80,y:80,width:400,height:220),name:"Synthetic Document")
        let selector = WindowCaptureSelector(candidates:{[]})
        reviewSelector = selector
        return WindowSelectionView(frame:CGRect(x:0,y:0,width:640,height:400),origin:.zero,primaryHeight:400,candidates:[candidate],selector:selector)
    }
    func cancel() { finish(nil) }
    func finish(_ target: WindowCaptureTarget?) {
        let continuation = continuation; self.continuation = nil
        panel?.orderOut(nil); panel?.close(); panel = nil
        continuation?.resume(returning: target)
    }
    private func showPanel() {
        guard let first = NSScreen.screens.first else { cancel(); return }
        let frame = NSScreen.screens.dropFirst().reduce(first.frame) { $0.union($1.frame) }
        let panel = CaptureSelectionPanel(frame: frame)
        let view = WindowSelectionView(frame: CGRect(origin:.zero,size:frame.size), origin:frame.origin,
            primaryHeight:first.frame.height, candidates:choices, selector:self)
        panel.contentView = view
        panel.acceptsMouseMovedEvents = true
        panel.orderFrontRegardless(); panel.makeKey(); panel.makeFirstResponder(view)
        self.panel = panel
    }
}

@MainActor private final class WindowSelectionView: NSView {
    let origin: CGPoint
    let primaryHeight: CGFloat
    let candidates: [WindowCaptureCandidate]
    weak var selector: WindowCaptureSelector?
    private var selected = 0 { didSet { needsDisplay = true; setAccessibilityValue(candidates[selected].name) } }
    override var acceptsFirstResponder: Bool { true }
    init(frame:CGRect, origin:CGPoint, primaryHeight:CGFloat, candidates:[WindowCaptureCandidate], selector:WindowCaptureSelector) {
        self.origin = origin; self.primaryHeight = primaryHeight; self.candidates = candidates; self.selector = selector
        super.init(frame:frame)
        setAccessibilityElement(true); setAccessibilityRole(.group); setAccessibilityLabel("Select a window")
        setAccessibilityValue(candidates.first?.name)
        setAccessibilityHelp("Tab chooses the next window; Shift-Tab chooses the previous. Return captures; Escape cancels.")
        setAccessibilityCustomActions([
            NSAccessibilityCustomAction(name:"Next Window",handler:{ [weak self] in self?.step(1); return true }),
            NSAccessibilityCustomAction(name:"Capture",handler:{ [weak self] in self?.confirm(); return true }),
            NSAccessibilityCustomAction(name:"Cancel",handler:{ [weak self] in self?.selector?.cancel(); return true })
        ])
    }
    required init?(coder:NSCoder) { nil }
    override func draw(_ dirtyRect:NSRect) {
        guard candidates.indices.contains(selected) else { return }
        let candidate = candidates[selected]
        let rect = CGRect(x:candidate.frame.minX-origin.x,y:primaryHeight-candidate.frame.maxY-origin.y,width:candidate.frame.width,height:candidate.frame.height)
        let shade = NSBezierPath(rect:bounds); shade.append(NSBezierPath(rect:rect)); shade.windingRule = .evenOdd
        NSColor.black.withAlphaComponent(0.28).setFill(); shade.fill()
        NSColor.controlAccentColor.setStroke(); let border = NSBezierPath(rect:rect.insetBy(dx:2,dy:2)); border.lineWidth = 4; border.stroke()
        let label = CGRect(x:max(8,rect.minX),y:max(8,rect.minY-40),width:min(480,bounds.width-16),height:28)
        NSColor.black.withAlphaComponent(0.9).setFill(); NSBezierPath(roundedRect:label,xRadius:8,yRadius:8).fill()
        let text = "\(candidate.name) · Click or Return to capture · Esc to cancel"
        let style = NSMutableParagraphStyle(); style.lineBreakMode = .byTruncatingMiddle
        (text as NSString).draw(in:label.insetBy(dx:8,dy:4),withAttributes:[.font:NSFont.systemFont(ofSize:13),.foregroundColor:NSColor.white,.paragraphStyle:style])
    }
    override func mouseMoved(with event:NSEvent) {
        let point = convert(event.locationInWindow,from:nil)
        let desktop = CGPoint(x:point.x+origin.x,y:primaryHeight-point.y-origin.y)
        if let index = candidates.firstIndex(where: { $0.frame.contains(desktop) }) { selected = index }
    }
    override func mouseDown(with event:NSEvent) {
        let point = convert(event.locationInWindow,from:nil)
        let desktop = CGPoint(x:point.x+origin.x,y:primaryHeight-point.y-origin.y)
        guard let index = candidates.firstIndex(where: { $0.frame.contains(desktop) }) else { return }
        selected = index
        confirm()
    }
    override func keyDown(with event:NSEvent) {
        switch event.keyCode {
        case 53: selector?.cancel()
        case 36: confirm()
        case 48: step(event.modifierFlags.contains(.shift) ? -1:1)
        case 123,126: step(-1)
        case 124,125: step(1)
        default: break
        }
    }
    private func step(_ delta:Int) { if !candidates.isEmpty { selected = (selected+delta+candidates.count)%candidates.count } }
    private func confirm() { if candidates.indices.contains(selected) { selector?.finish(candidates[selected].target) } }
}

import AppKit
import Testing
import FreeshotsCore
@testable import Freeshots

@MainActor @Test func areaCancellationReturnsNoResult() async {
    let selector = AreaCaptureSelector(displays: { [] }, present: { $0.cancel(); $0.cancel() })
    #expect(await selector.select() == nil)
    #expect(!selector.isSelecting)
}

@MainActor @Test func selectorCoordinatesMatchRasterLayout() {
    #expect(AreaCaptureSelector.desktopRect(from: CGRect(x: -80, y: 100, width: 40, height: 50), primaryHeight: 1000) == CGRect(x: -80, y: 850, width: 40, height: 50))
}

@MainActor @Test func areaCaptureRevalidatesGeometry() async {
    let invalid = AreaCaptureTarget(rect: CGRect(x: 0, y: 0, width: 10, height: 10), displays: [])
    await #expect(throws: (any Error).self) { try await ScreenCaptureService.shared.captureArea(invalid) }
}

@MainActor @Test func selectorDimensionsUseBackingScale() throws {
    let display = DisplayCaptureSnapshot(uuid:"retina",bounds:CGRect(x:0,y:0,width:1000,height:800),scale:2,rotation:0)
    let selector = AreaCaptureSelector(displays:{[display]})
    let size = try #require(selector.pixelSize(for:CGRect(x:10.25,y:20.25,width:100,height:80)))
    #expect(size == CGSize(width:201,height:161))
    #expect(selector.pixelSize(for:.zero) == nil)
}

@MainActor private func areaMouse(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat,
                                  shift: Bool = false) -> NSEvent {
    NSEvent.mouseEvent(with:type,location:CGPoint(x:x,y:y),modifierFlags:shift ? .shift:[],
        timestamp:0,windowNumber:0,context:nil,eventNumber:0,clickCount:1,pressure:1)!
}

@MainActor private let selectionDisplay = DisplayCaptureSnapshot(uuid:"test",
    bounds:CGRect(x:0,y:0,width:1000,height:800),scale:2,rotation:0)

@MainActor @Test func ordinaryAreaDragCapturesOnRelease() async {
    let selector = AreaCaptureSelector(displays:{[selectionDisplay]},present:{ selector in
        let view = AreaSelectionView(frame:selectionDisplay.bounds,origin:.zero,primaryHeight:800,selector:selector)
        view.mouseDown(with:areaMouse(.leftMouseDown,100,200))
        view.mouseDragged(with:areaMouse(.leftMouseDragged,300,400))
        #expect(selector.isSelecting)
        view.mouseUp(with:areaMouse(.leftMouseUp,300,400))
        #expect(!selector.isSelecting)
        selector.cancel() // A regression must fail instead of hanging the continuation.
    })
    #expect(await selector.select()?.rect == CGRect(x:100,y:400,width:200,height:200))
}

@MainActor @Test(arguments:[false,true]) func shiftAreaDragKeepsAdjustableSelection(shiftAtStart:Bool) async {
    let selector = AreaCaptureSelector(displays:{[selectionDisplay]},present:{ selector in
        let view = AreaSelectionView(frame:selectionDisplay.bounds,origin:.zero,primaryHeight:800,selector:selector)
        view.mouseDown(with:areaMouse(.leftMouseDown,100,200,shift:shiftAtStart))
        view.mouseDragged(with:areaMouse(.leftMouseDragged,300,400,shift:true))
        view.mouseUp(with:areaMouse(.leftMouseUp,300,400,shift:true))
        #expect(selector.isSelecting)
        // Releasing Shift after the first drag must still allow edge adjustment.
        view.mouseDown(with:areaMouse(.leftMouseDown,300,300))
        view.mouseDragged(with:areaMouse(.leftMouseDragged,340,300))
        view.mouseUp(with:areaMouse(.leftMouseUp,340,300))
        #expect(selector.isSelecting)
        view.keyDown(with:NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[],
            timestamp:0,windowNumber:0,context:nil,characters:"\r",charactersIgnoringModifiers:"\r",isARepeat:false,keyCode:36)!)
        selector.cancel()
    })
    #expect(await selector.select()?.rect == CGRect(x:100,y:400,width:240,height:200))
}

@MainActor @Test func releasingShiftBeforeMouseUpCapturesImmediately() async {
    let selector = AreaCaptureSelector(displays:{[selectionDisplay]},present:{ selector in
        let view = AreaSelectionView(frame:selectionDisplay.bounds,origin:.zero,primaryHeight:800,selector:selector)
        view.mouseDown(with:areaMouse(.leftMouseDown,100,200,shift:true))
        view.mouseDragged(with:areaMouse(.leftMouseDragged,300,400,shift:true))
        view.mouseUp(with:areaMouse(.leftMouseUp,320,400))
        #expect(!selector.isSelecting)
        selector.cancel()
    })
    #expect(await selector.select()?.rect == CGRect(x:100,y:400,width:220,height:200))
}

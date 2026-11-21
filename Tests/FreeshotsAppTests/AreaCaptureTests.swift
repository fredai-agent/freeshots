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

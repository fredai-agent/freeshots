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

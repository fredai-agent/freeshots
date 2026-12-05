import Foundation
import Testing
@testable import FreeshotsCore

@Test func captureScaleKeepsTheReportedFactorWhenTheBackingStoreMatches() {
    let scale = DisplayPointScale.resolve(reported: 2, pointSize: CGSize(width: 2560, height: 1440), backingSize: CGSize(width: 5120, height: 2880))
    #expect(scale == 2)
}

@Test func captureScaleFollowsTheBackingStoreWhenTheReportedFactorDisagrees() {
    let scale = DisplayPointScale.resolve(reported: 2, pointSize: CGSize(width: 3840, height: 2160), backingSize: CGSize(width: 3840, height: 2160))
    #expect(scale == 1)
}

@Test func mixedScaleRasterDimensions() throws {
    let displays = [
        DisplayCaptureSnapshot(uuid: "a", bounds: .init(x: 0, y: 0, width: 100, height: 100), scale: 1, rotation: 0),
        DisplayCaptureSnapshot(uuid: "b", bounds: .init(x: 100, y: 0, width: 100, height: 100), scale: 2, rotation: 0)
    ]
    let layout = try AreaRasterLayout(rect: .init(x: 50, y: 10, width: 100, height: 30), displays: displays)
    #expect(layout.scale == 2)
    #expect(layout.pixelBounds.size == CGSize(width: 200, height: 60))
    #expect(layout.slices.map(\.destinationRect) == [CGRect(x: 0, y: 0, width: 100, height: 60), CGRect(x: 100, y: 0, width: 100, height: 60)])
    #expect(layout.slices[1].sourceRect == CGRect(x: 0, y: 10, width: 50, height: 30))
}

@Test func rasterHandlesNegativeOriginsAndGaps() throws {
    let displays = [DisplayCaptureSnapshot(uuid: "a", bounds: .init(x: -100, y: -100, width: 100, height: 100), scale: 2, rotation: 0)]
    let layout = try AreaRasterLayout(rect: .init(x: -50.25, y: -40, width: 100, height: 20), displays: displays)
    #expect(layout.pixelBounds.width == 201)
    #expect(layout.slices.count == 1)
    #expect(layout.slices[0].sourceRect.minX == 49.75)
    #expect(layout.slices[0].destinationRect.width == 100.5)
    #expect(throws: (any Error).self) { try AreaRasterLayout(rect: .zero, displays: displays) }
}

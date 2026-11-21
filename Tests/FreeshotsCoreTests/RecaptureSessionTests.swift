import Foundation
import Testing
@testable import FreeshotsCore

@Test func targetsAreIndependentAndSessionOnly() {
    var session = RecaptureSession()
    let area = CaptureTarget.area(.init(rect: .init(x: 0, y: 0, width: 100, height: 100), displays: []))
    let window = CaptureTarget.window(.init(windowID: 42, ownerPID: 9, ownerLaunchDate: Date(timeIntervalSince1970: 1)))
    session.recordSuccess(area)
    session.recordSuccess(window)
    session.recordSuccess(.screen(displayUUID: "screen"))
    #expect(session.target(for: .area) == area)
    #expect(session.target(for: .window) == window)
    #expect(session.target(for: .display) == .screen(displayUUID: "screen"))
    #expect(RecaptureSession().target(for: .area) == nil)
}

@Test func areaConfigurationMustMatch() {
    let original = DisplayCaptureSnapshot(uuid: "a", bounds: .init(x: -100, y: 0, width: 100, height: 100), scale: 2, rotation: 0)
    let target = AreaCaptureTarget(rect: .init(x: -90, y: 10, width: 40, height: 40), displays: [original])
    #expect(target.isAvailable(in: [original]))
    #expect(!target.isAvailable(in: []))
    #expect(!target.isAvailable(in: [.init(uuid: "a", bounds: original.bounds, scale: 1, rotation: 0)]))
    #expect(!target.isAvailable(in: [.init(uuid: "b", bounds: original.bounds, scale: 2, rotation: 0)]))
}

@Test func targetIdentityIgnoresDisplayOrderAndPointer() {
    let a = DisplayCaptureSnapshot(uuid: "a", bounds: .init(x: 0, y: 0, width: 100, height: 100), scale: 1, rotation: 0)
    let b = DisplayCaptureSnapshot(uuid: "b", bounds: .init(x: 100, y: 0, width: 100, height: 100), scale: 2, rotation: 0)
    #expect(DisplayCaptureSnapshot.find(uuid: "a", in: [b, a]) == a)
    #expect(DisplayCaptureSnapshot.find(uuid: "missing", in: [a, b]) == nil)
}

@Test func windowIdentityRejectsReplacement() {
    let target = WindowCaptureTarget(windowID: 42, ownerPID: 9, ownerLaunchDate: Date(timeIntervalSince1970: 1))
    #expect(target.matches(windowID: 42, ownerPID: 9, ownerLaunchDate: Date(timeIntervalSince1970: 1)))
    #expect(!target.matches(windowID: 43, ownerPID: 9, ownerLaunchDate: Date(timeIntervalSince1970: 1)))
    #expect(!target.matches(windowID: 42, ownerPID: 9, ownerLaunchDate: Date(timeIntervalSince1970: 2)))
}

@Test func actionIdentifiersStayCompatible() {
    #expect(CaptureAction.allCases.map(\.identifier) == [1,2,3,4,5,6])
    #expect(CaptureAction.allCases.map(\.storageKey) == ["area","window","display","recaptureArea","recaptureWindow","recaptureScreen"])
}

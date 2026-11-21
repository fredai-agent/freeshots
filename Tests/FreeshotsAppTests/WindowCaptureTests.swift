import Foundation
import Testing
import FreeshotsCore
@testable import Freeshots

@MainActor @Test func temporaryWindowUnavailabilityRetainsIdentity() async throws {
    let target = WindowCaptureTarget(windowID: UInt32.max, ownerPID: -1, ownerLaunchDate: .distantPast)
    #expect(try await ScreenCaptureService.shared.availability(of:.window(target)) == .unavailable)
    #expect(target.windowID == UInt32.max)
}

@MainActor @Test func windowSelectionCancellationReturnsOnce() async throws {
    let selector = WindowCaptureSelector(candidates: { [] }, present: { $0.cancel(); $0.cancel() })
    #expect(try await selector.select() == nil)
}

@MainActor @Test func screenTargetResolvesCurrentDimensions() {
    let display = DisplayCaptureSnapshot(uuid:"screen",bounds:CGRect(x:-100,y:0,width:500,height:300),scale:2,rotation:0)
    let config = ScreenCaptureService.screenConfiguration(for:display)
    #expect(config.width == 1000 && config.height == 600)
    #expect(!config.showsCursor)
}

@MainActor @Test func windowShadowUsesCurrentPreference() {
    #expect(ScreenCaptureService.windowConfiguration(includeWindowShadow:false).ignoreShadows)
    #expect(!ScreenCaptureService.windowConfiguration(includeWindowShadow:true).ignoreShadows)
}

@MainActor @Test func unavailableDisplayIdentityIsSafe() {
    #expect(ScreenCaptureService.displayUUID(UInt32.max).isEmpty)
}

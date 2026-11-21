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

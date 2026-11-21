import AppKit
import FreeshotsCore

enum CaptureSource {
    case selection(CaptureMode, displayUUID: String?)
    case target(CaptureTarget)
}
struct CaptureRequest {
    let source: CaptureSource
    let includeWindowShadow: Bool
    let delaySeconds: Int
}
struct CaptureResult {
    let image: NSImage
    let name: String
    let target: CaptureTarget
}
enum RecaptureAvailability: Equatable, Sendable { case ready, unavailable }

@MainActor protocol ScreenCapturing {
    func capture(_ request: CaptureRequest) async throws -> CaptureResult?
    func availability(of target: CaptureTarget) async throws -> RecaptureAvailability
}

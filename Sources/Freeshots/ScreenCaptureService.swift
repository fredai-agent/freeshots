import AppKit
import ScreenCaptureKit
import FreeshotsCore

@MainActor
final class ScreenCaptureService: ScreenCapturing {
    static let shared = ScreenCaptureService()
    private init() {}

    func availability(of target: CaptureTarget) async throws -> RecaptureAvailability {
        switch target {
        case .area(let area): return area.isAvailable(in:currentDisplaySnapshots()) ? .ready:.unavailable
        case .screen(let uuid): return currentDisplaySnapshots().contains { $0.uuid == uuid } ? .ready:.unavailable
        case .window(let window): return try await matchingWindow(window) == nil ? .unavailable:.ready
        }
    }

    func capture(_ request: CaptureRequest) async throws -> CaptureResult? {
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else { throw Failure.permissionDenied }
        let target: CaptureTarget
        switch request.source {
        case .target(let value): target = value
        case .selection(let mode, let screenUUID):
            switch mode {
            case .area:
                guard let selected = await AreaCaptureSelector(displays:Self.currentDisplaySnapshots).select() else { return nil }
                target = .area(selected)
            case .window:
                guard let selected = try await WindowCaptureSelector(candidates:Self.windowCandidates).select() else { return nil }
                target = .window(selected)
            case .display:
                guard let uuid = screenUUID, currentDisplaySnapshots().contains(where: { $0.uuid == uuid }) else { throw Failure.targetUnavailable }
                target = .screen(displayUUID:uuid)
            }
        }
        if request.delaySeconds > 0 {
            let location = NSEvent.mouseLocation
            guard let screen = NSScreen.screens.first(where: { $0.frame.contains(location) }) ?? NSScreen.main,
                  await CaptureCountdownOverlay.shared.run(on:screen,seconds:request.delaySeconds) else { return nil }
        }
        try Task.checkCancellation()
        // Give closed selector/countdown windows time to leave the compositor.
        try await Task.sleep(for:.milliseconds(80))
        guard try await availability(of:target) == .ready else { throw Failure.targetUnavailable }
        let image: NSImage
        var name = ScreenshotExport.defaultName
        switch target {
        case .area(let area): image = try await captureArea(area)
        case .window(let window):
            image = try await captureWindow(window,includeWindowShadow:request.includeWindowShadow)
            if let match = try await matchingWindow(window) {
                let title = match.title?.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
                name = title.isEmpty ? (match.owningApplication?.applicationName ?? name):title
            }
        case .screen(let uuid):
            guard let display = currentDisplaySnapshots().first(where: { $0.uuid == uuid }) else { throw Failure.targetUnavailable }
            image = try await captureArea(.init(rect:display.bounds,displays:[display]))
        }
        try Task.checkCancellation()
        return CaptureResult(image:image,name:name,target:target)
    }

    // Compatibility for the coordinator until the common action dispatcher is wired.
    func capture(_ mode:CaptureMode, includeWindowShadow:Bool, targetScreen:NSScreen? = nil,
                 delaySeconds:Int = 0, onInteractiveSelection:(@MainActor () async -> Bool)? = nil) async throws -> NSImage? {
        let screen = targetScreen ?? NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main
        let id = (screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
        let result = try await capture(CaptureRequest(source:.selection(mode,displayUUID:id.map(Self.displayUUID)),
            includeWindowShadow:includeWindowShadow,delaySeconds:mode == .display ? 0:delaySeconds))
        return result?.image
    }
    enum Failure: Error { case permissionDenied, commandFailed, targetUnavailable }
}

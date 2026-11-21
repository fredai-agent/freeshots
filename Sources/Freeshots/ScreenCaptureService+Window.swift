import AppKit
import ScreenCaptureKit
import FreeshotsCore

extension ScreenCaptureService {
    static func windowCandidates() async throws -> [WindowCaptureCandidate] {
        let content = try await SCShareableContent.excludingDesktopWindows(true,onScreenWindowsOnly:true)
        let order = (CGWindowListCopyWindowInfo(.optionOnScreenOnly,kCGNullWindowID) as? [[String:Any]] ?? [])
            .compactMap { ($0[kCGWindowNumber as String] as? NSNumber)?.uint32Value }
        let ranking = Dictionary(order.enumerated().map { ($1,$0) },uniquingKeysWith:{ first,_ in first })
        return content.windows.compactMap { window -> WindowCaptureCandidate? in
            guard window.isOnScreen, window.windowLayer == 0, window.frame.width > 1, window.frame.height > 1,
                  let app = window.owningApplication, app.processID != ProcessInfo.processInfo.processIdentifier,
                  let launch = NSRunningApplication(processIdentifier:app.processID)?.launchDate else { return nil }
            let title = window.title?.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
            return .init(target:.init(windowID:window.windowID,ownerPID:app.processID,ownerLaunchDate:launch),
                frame:window.frame,name:title.isEmpty ? app.applicationName:title)
        }.sorted { (ranking[$0.target.windowID] ?? Int.max) < (ranking[$1.target.windowID] ?? Int.max) }
    }

    func matchingWindow(_ target:WindowCaptureTarget) async throws -> SCWindow? {
        guard NSRunningApplication(processIdentifier:target.ownerPID)?.launchDate == target.ownerLaunchDate else { return nil }
        let content = try await SCShareableContent.excludingDesktopWindows(true,onScreenWindowsOnly:false)
        return content.windows.first {
            $0.isOnScreen && $0.windowID == target.windowID && $0.owningApplication?.processID == target.ownerPID
        }
    }
    func captureWindow(_ target:WindowCaptureTarget, includeWindowShadow:Bool) async throws -> NSImage {
        guard let window = try await matchingWindow(target) else { throw Failure.targetUnavailable }
        let configuration = Self.windowConfiguration(includeWindowShadow:includeWindowShadow)
        let result = try await SCScreenshotManager.captureScreenshot(contentFilter:SCContentFilter(desktopIndependentWindow:window),configuration:configuration)
        guard let image = result.sdrImage, try await matchingWindow(target) != nil else { throw Failure.targetUnavailable }
        return NSImage(cgImage:image,size:NSSize(width:image.width,height:image.height))
    }
    func captureScreen(displayUUID uuid:String) async throws -> NSImage {
        guard let snapshot = currentDisplaySnapshots().first(where: { $0.uuid == uuid }) else { throw Failure.targetUnavailable }
        let content = try await SCShareableContent.excludingDesktopWindows(false,onScreenWindowsOnly:true)
        guard let display = content.displays.first(where: { Self.displayUUID($0.displayID) == uuid }) else { throw Failure.targetUnavailable }
        let configuration = Self.screenConfiguration(for:snapshot)
        let result = try await SCScreenshotManager.captureScreenshot(contentFilter:SCContentFilter(display:display,excludingWindows:[]),configuration:configuration)
        guard let image = result.sdrImage, currentDisplaySnapshots().contains(where: { $0.uuid == uuid }) else { throw Failure.targetUnavailable }
        return NSImage(cgImage:image,size:NSSize(width:image.width,height:image.height))
    }

    static func screenConfiguration(for snapshot:DisplayCaptureSnapshot) -> SCScreenshotConfiguration {
        let configuration = SCScreenshotConfiguration()
        configuration.showsCursor = false
        configuration.width = Int((snapshot.bounds.width*snapshot.scale).rounded())
        configuration.height = Int((snapshot.bounds.height*snapshot.scale).rounded())
        return configuration
    }
    static func windowConfiguration(includeWindowShadow:Bool) -> SCScreenshotConfiguration {
        let configuration = SCScreenshotConfiguration()
        configuration.showsCursor = false
        configuration.ignoreShadows = !includeWindowShadow
        return configuration
    }

}

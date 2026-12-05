import AppKit
import ScreenCaptureKit
import FreeshotsCore

extension ScreenCaptureService {
    static func displayUUID(_ id: CGDirectDisplayID) -> String {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return "" }
        return CFUUIDCreateString(nil,uuid) as String
    }
    static func currentDisplaySnapshots() -> [DisplayCaptureSnapshot] {
        let screens = NSScreen.screens
        guard let primaryHeight = screens.first?.frame.height else { return [] }
        return screens.compactMap { screen in
            guard let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value else { return nil }
            let uuid = displayUUID(id)
            guard !uuid.isEmpty else { return nil }
            let points = screen.frame.size
            let backing = screen.convertRectToBacking(CGRect(origin: .zero, size: points)).size
            let scale = DisplayPointScale.resolve(reported: screen.backingScaleFactor, pointSize: points, backingSize: backing)
            let bounds = AreaCaptureSelector.desktopRect(from: screen.frame, primaryHeight: primaryHeight)
            return .init(uuid: uuid, bounds: bounds, scale: scale, rotation: CGDisplayRotation(id))
        }
    }
    func currentDisplaySnapshots() -> [DisplayCaptureSnapshot] { Self.currentDisplaySnapshots() }

    func captureArea(_ target: AreaCaptureTarget) async throws -> NSImage {
        guard target.isAvailable(in: currentDisplaySnapshots()) else { throw Failure.targetUnavailable }
        let layout = try AreaRasterLayout(rect: target.rect, displays: target.displays)
        guard layout.pixelBounds.width <= 32768, layout.pixelBounds.height <= 32768,
              layout.pixelBounds.width * layout.pixelBounds.height <= 160_000_000,
              let context = CGContext(data:nil,width:Int(layout.pixelBounds.width),height:Int(layout.pixelBounds.height),bitsPerComponent:8,bytesPerRow:0,
                  space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { throw Failure.commandFailed }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly:true)
        let overlayIDs = Set(NSApp.windows.filter { $0 is CaptureSelectionPanel }.compactMap { UInt32(exactly:$0.windowNumber) })
        let excluded = content.windows.filter { overlayIDs.contains($0.windowID) }
        for slice in layout.slices {
            guard let display = content.displays.first(where: { Self.displayUUID($0.displayID) == slice.displayUUID }),
                  let snapshot = target.displays.first(where: { $0.uuid == slice.displayUUID }) else { throw Failure.targetUnavailable }
            let configuration = SCScreenshotConfiguration()
            configuration.showsCursor = false
            configuration.sourceRect = slice.sourceRect
            configuration.width = Int(ceil(slice.sourceRect.width * snapshot.scale))
            configuration.height = Int(ceil(slice.sourceRect.height * snapshot.scale))
            let result = try await SCScreenshotManager.captureScreenshot(contentFilter: SCContentFilter(display:display, excludingWindows:excluded), configuration:configuration)
            guard let image = result.sdrImage else { throw Failure.commandFailed }
            let destination = slice.destinationRect
            context.draw(image, in:CGRect(x:destination.minX,y:layout.pixelBounds.height-destination.maxY,width:destination.width,height:destination.height))
        }
        guard target.isAvailable(in:currentDisplaySnapshots()), let image = context.makeImage() else { throw Failure.targetUnavailable }
        return NSImage(cgImage:image,size:NSSize(width:image.width,height:image.height))
    }
}

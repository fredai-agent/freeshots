import AppKit
import ScreenCaptureKit

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.isEmpty || arguments.contains("--help") {
    print("Usage: swift tools/recapture_probe.swift --list | --test-window --output <directory> | --rect x,y,width,height --output <directory> | --window <id> --output <directory>")
    exit(0)
}
func option(_ key: String) -> String? {
    arguments.firstIndex(of: key).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
}

NSApplication.shared.setActivationPolicy(.accessory)
Task { @MainActor in
    do {
        guard CGPreflightScreenCaptureAccess() else { throw NSError(domain: "FreeshotsProbe", code: 2, userInfo: [NSLocalizedDescriptionKey: "Screen Recording permission unavailable; no image captured."]) }
        var testWindow: NSWindow?
        if arguments.contains("--test-window") {
            let window = NSWindow(contentRect: NSRect(x: 160, y: 160, width: 400, height: 240), styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = "Freeshots Synthetic Capture Probe"
            window.isReleasedWhenClosed = false
            window.contentView?.wantsLayer = true
            window.contentView?.layer?.backgroundColor = NSColor.systemBlue.cgColor
            window.orderFrontRegardless()
            testWindow = window
            try await Task.sleep(for: .milliseconds(250))
        }
        defer { testWindow?.close() }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        if arguments.contains("--list") {
            for screen in NSScreen.screens {
                let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
                print("display id=\(id) uuid=\(CGDisplayCreateUUIDFromDisplayID(id).takeRetainedValue()) bounds=\(CGDisplayBounds(id)) scale=\(screen.backingScaleFactor) rotation=\(CGDisplayRotation(id))")
            }
            print("windows=\(content.windows.count); no titles or screenshot pixels logged")
            exit(0)
        }
        let configuration = SCScreenshotConfiguration()
        configuration.showsCursor = false
        configuration.ignoreShadows = true
        let output: SCScreenshotOutput
        if let raw = option("--rect") {
            let numbers = raw.split(separator: ",").compactMap { Double($0) }
            guard numbers.count == 4, numbers.allSatisfy(\.isFinite), numbers[2] > 0, numbers[3] > 0 else { throw CocoaError(.validationMissingMandatoryProperty) }
            let rect = CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])
            output = try await SCScreenshotManager.captureScreenshot(rect: rect, configuration: configuration)
        } else {
            let id = testWindow.map { UInt32($0.windowNumber) } ?? option("--window").flatMap(UInt32.init)
            guard let id, let window = content.windows.first(where: { $0.windowID == id }) else { throw CocoaError(.fileReadNoSuchFile) }
            output = try await SCScreenshotManager.captureScreenshot(contentFilter: SCContentFilter(desktopIndependentWindow: window), configuration: configuration)
            print("captured original windowID=\(id) onScreen=\(window.isOnScreen) size=\(window.frame.size)")
        }
        guard let image = output.sdrImage, let destination = option("--output") else { throw CocoaError(.fileWriteInvalidFileName) }
        let directory = URL(fileURLWithPath: destination, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
        try data.write(to: directory.appendingPathComponent("probe.png"), options: .atomic)
        print("PNG \(image.width)×\(image.height); local output only")
        exit(0)
    } catch {
        FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
        exit(2)
    }
}
RunLoop.main.run()

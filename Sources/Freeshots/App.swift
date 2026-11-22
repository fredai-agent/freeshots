import AppKit
import Observation
import SwiftUI
import UniformTypeIdentifiers
import Vision
import ScreenCaptureKit
import FreeshotsCore
import FreeshotsRendering

@main
struct FreeshotsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var coordinator = CaptureCoordinator.shared
    @State private var hotkeys = HotkeyCenter.shared
    @ObservedObject private var menuState = EditorMenuState.shared

    var body: some Scene {
        MenuBarExtra("Freeshots", systemImage: "viewfinder") {
            CaptureMenu(delegate: delegate)
                .environment(coordinator)
                .environment(hotkeys)
                .themed()
                .appAppearance()
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView()
                .focusEffectDisabled()
                .environment(hotkeys)
                .themed()
        }
        .windowResizability(.contentSize)

        Window("About Freeshots", id: "about") {
            AboutFreeshotsView()
                .frame(width: 420, height: 470)
                .onDisappear { delegate.aboutWindowDidClose() }
        }
        .defaultSize(width: 420, height: 470)
        .windowResizability(.contentSize)
        .commands {
            EditorMenuCommands(coordinator: coordinator, hasImage: menuState.hasImage, recaptureReady: menuState.recaptureReady, isCapturing: menuState.isCapturing, shortcutBindings: menuState.shortcutBindings)
            CommandGroup(replacing: .appInfo) {
                Button("About Freeshots") { delegate.showAboutFreeshots(nil) }
            }
        }
    }
}

@MainActor
@Observable
final class CaptureCoordinator {
    static let shared: CaptureCoordinator = {
        if ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EDITOR"] == "1" {
            let suite = UserDefaults(suiteName:"Freeshots-preview-editor-\(UUID())")!
            suite.set(false,forKey:"rememberLastScreenshot")
            return CaptureCoordinator(preferences:suite)
        }
        return CaptureCoordinator()
    }()
    var requestedMode: CaptureMode?
    var screenshot: NSImage? { didSet { EditorMenuState.shared.hasImage = screenshot != nil } }
    var screenshotName = ScreenshotExport.defaultName
    private(set) var hasRememberedScreenshot = false
    private let captureService: any ScreenCapturing
    private let preferences: UserDefaults
    private let confirmDiscardHook: (() async -> Bool)?
    private let hideEditorHook: (() -> Void)?
    private let showEditorHook: (() -> Void)?
    @ObservationIgnored private var availabilityObservers: [NSObjectProtocol] = []
    private(set) var isCapturing = false { didSet { EditorMenuState.shared.isCapturing = isCapturing } }
    private(set) var recaptureSession = RecaptureSession()
    private(set) var recaptureAvailability: [CaptureMode:RecaptureAvailability] = [:] {
        didSet { EditorMenuState.shared.recaptureReady = Set(recaptureAvailability.compactMap { $0.value == .ready ? $0.key:nil }) }
    }
    var captureError: String?
    var screenRecordingPermissionMissing = false
    var statusMessage: String?
    private(set) var isRecognizingText = false
    var appearance: ScreenshotAppearance {
        get { markup.appearance }
        set { markup.setAppearance(newValue, sourcePresetID: markup.sourcePresetID) }
    }
    private func persistAppearance(_ value: ScreenshotAppearance, sourceID: UUID?) {
        guard ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EDITOR"] != "1" else { return }
        if let data = try? JSONEncoder().encode(value) {
            preferences.set(data, forKey: "screenshotAppearance")
            preferences.set(sourceID?.uuidString, forKey: "screenshotAppearanceSourcePresetID")
        }
    }

    var markup = MarkupDocument()
    var presetsPresented = false
    var presetNamingRequest: PresetNamingRequest?
    @ObservationIgnored lazy var presets: AppearancePresetController = {
        let preview = ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EDITOR"] == "1"
        let url = preview ? FileManager.default.temporaryDirectory.appendingPathComponent("Freeshots-preview-\(UUID()).json") : AppearancePresetStore.defaultURL
        let controller = AppearancePresetController(store: AppearancePresetStore(url: url), document: markup)
        controller.load()
        return controller
    }()

    func requestPresetName(_ request: PresetNamingRequest) {
        presetsPresented = false
        Task { @MainActor in
            await Task.yield()
            presetNamingRequest = request
        }
    }
    private var savedAnnotations: [ScreenshotMark]?
    private var savedCropRect: CGRect?
    private var editorPanel: NSPanel?

    private var hasUnsavedMarkup: Bool {
        (!markup.annotations.isEmpty && markup.annotations != savedAnnotations)
            || markup.cropRect != (savedCropRect ?? CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    init(captureService: any ScreenCapturing = ScreenCaptureService.shared,
         preferences: UserDefaults = .standard, confirmDiscard: (() async -> Bool)? = nil,
         hideEditor: (() -> Void)? = nil, showEditor: (() -> Void)? = nil) {
        self.captureService = captureService; self.preferences = preferences
        self.confirmDiscardHook = confirmDiscard; self.hideEditorHook = hideEditor; self.showEditorHook = showEditor
        if ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EDITOR"] != "1" { preferences.removeObject(forKey: "lastScreenshot") }
        hasRememberedScreenshot = ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EDITOR"] != "1" && LastScreenshotStore.hasImage
        if ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EDITOR"] != "1",
           let data = preferences.data(forKey: "screenshotAppearance"),
           let value = try? JSONDecoder().decode(ScreenshotAppearance.self, from: data) {
            markup.restoreWorkingAppearance(value, sourcePresetID: preferences.string(forKey: "screenshotAppearanceSourcePresetID").flatMap(UUID.init(uuidString:)))
        }
        markup.onWorkingAppearanceChange = { [weak self] value, source in self?.persistAppearance(value, sourceID: source) }
        if preferences === UserDefaults.standard && ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EDITOR"] != "1" {
            availabilityObservers.append(NotificationCenter.default.addObserver(forName:NSApplication.didChangeScreenParametersNotification,object:nil,queue:.main) { [weak self] _ in
                Task { @MainActor in await self?.refreshRecaptureAvailability() }
            })
            availabilityObservers.append(NotificationCenter.default.addObserver(forName:NSMenu.didBeginTrackingNotification,object:nil,queue:.main) { [weak self] _ in
                Task { @MainActor in await self?.refreshRecaptureAvailability() }
            })
            availabilityObservers.append(NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.didTerminateApplicationNotification,object:nil,queue:.main) { [weak self] _ in
                Task { @MainActor in await self?.refreshRecaptureAvailability() }
            })
        }
    }

    func seedRecapturePreview(ready:Bool) {
        guard ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EDITOR"] == "1",
              let display = ScreenCaptureService.currentDisplaySnapshots().first else { return }
        recaptureSession.recordSuccess(.area(.init(rect:display.bounds,displays:[display])))
        recaptureSession.recordSuccess(.screen(displayUUID:display.uuid))
        if let id = editorPanel?.windowNumber, let validID = UInt32(exactly:id),
           let launch = NSRunningApplication.current.launchDate {
            recaptureSession.recordSuccess(.window(.init(windowID:validID,ownerPID:ProcessInfo.processInfo.processIdentifier,ownerLaunchDate:launch)))
        }
        let environment = ProcessInfo.processInfo.environment
        if let rawID = environment["FREESHOTS_PREVIEW_WINDOW_ID"], let id = UInt32(rawID),
           let rawPID = environment["FREESHOTS_PREVIEW_WINDOW_PID"], let pid = Int32(rawPID),
           let launch = NSRunningApplication(processIdentifier:pid)?.launchDate {
            recaptureSession.recordSuccess(.window(.init(windowID:id,ownerPID:pid,ownerLaunchDate:launch)))
        }
        if let values = environment["FREESHOTS_PREVIEW_AREA"]?.split(separator:",").compactMap({ Double($0) }), values.count == 4 {
            let rect = CGRect(x:values[0],y:values[1],width:values[2],height:values[3])
            recaptureSession.recordSuccess(.area(.init(rect:rect,displays:ScreenCaptureService.currentDisplaySnapshots().filter { $0.bounds.intersects(rect) })))
        }
        recaptureAvailability = Dictionary(uniqueKeysWithValues:CaptureMode.allCases.map { ($0,ready ? .ready:.unavailable) })
        if ready, let path = environment["FREESHOTS_PREVIEW_CAPTURE_REPORT"] {
            let errors = Dictionary(uniqueKeysWithValues:HotkeyCenter.shared.errors.map { ($0.key.storageKey,$0.value) })
            try? JSONEncoder().encode(errors).write(to:URL(fileURLWithPath:path+".shortcuts.json"),options:.atomic)
            try? Data("[]".utf8).write(to:URL(fileURLWithPath:path),options:.atomic)
        }
    }

    func clearRememberedScreenshot() {
        if ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EDITOR"] != "1" { LastScreenshotStore.clear() }
        hasRememberedScreenshot = false
    }

    private(set) var clipboardContainsImage = false

    func refreshClipboardAvailability() {
        clipboardContainsImage = NSPasteboard.general.canReadObject(forClasses: [NSImage.self], options: nil)
    }

    func showFloatingEditor() {
        NSApp.unhide(nil)
        NSApp.setActivationPolicy(.regular)
        AppDelegate.shared?.showApplicationMenu()
        NSApp.activate(ignoringOtherApps: true)
        if let editorPanel {
            editorPanel.orderFrontRegardless()
            editorPanel.makeKey()
            return
        }
        let panel = FloatingEditorPanel(
            contentRect: NSRect(x: 0, y: 0, width: KitMetric.editorWidth, height: KitMetric.editorHeight),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.title = screenshotName
        panel.minSize = NSSize(width: 960, height: 600)
        panel.isFloatingPanel = false
        panel.level = .normal
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.titlebarAppearsTransparent = false
        panel.titleVisibility = .visible
        panel.isReleasedWhenClosed = false
        let content: AnyView = KitGallery.enabled
            ? AnyView(KitGallery())
            : AnyView(ContentView())
        panel.contentView = NSHostingView(rootView: content.environment(self).environment(markup).themed().appAppearance())
        panel.delegate = panel
        panel.shouldCloseHandler = { [weak self] in self?.confirmClose() ?? true }
        panel.didCloseHandler = { [weak self] in self?.editorDidClose(panel) }
        editorPanel = panel
        panel.center()
        panel.orderFrontRegardless()
        panel.makeKey()
    }

    private func editorDidClose(_ panel: FloatingEditorPanel) {
        DispatchQueue.main.async {
            NSApp.setActivationPolicy(.accessory)
            AppDelegate.shared?.hideApplicationMenu()
            NSApp.hide(nil)
        }
    }

    func showLastScreenshot() {
        guard let remembered = LastScreenshotStore.load() else {
            hasRememberedScreenshot = false
            return
        }
        let image = remembered.image
        screenshot = image
        screenshotName = remembered.name
        editorPanel?.title = screenshotName
        requestedMode = nil
        markup.reset()
        savedAnnotations = nil
        savedCropRect = markup.cropRect
        statusMessage = nil
        showFloatingEditor()
    }

    func openImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.prompt = "Open"
        let completion: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard response == .OK, let url = panel.url, let image = NSImage(contentsOf: url) else { return }
            guard let self, self.confirmClose() else { return }
            self.screenshot = image
            self.screenshotName = url.deletingPathExtension().lastPathComponent
            self.editorPanel?.title = self.screenshotName
            self.requestedMode = nil
            self.captureError = nil
            self.screenRecordingPermissionMissing = false
            self.statusMessage = nil
            self.savedAnnotations = nil
            self.markup.reset()
            self.savedCropRect = self.markup.cropRect
            self.showFloatingEditor()
        }
        if let editorPanel, editorPanel.isVisible {
            panel.beginSheetModal(for: editorPanel, completionHandler: completion)
        } else {
            NSApp.unhide(nil)
            NSApp.setActivationPolicy(.regular)
            AppDelegate.shared?.showApplicationMenu()
            NSApp.activate(ignoringOtherApps: true)
            panel.begin(completionHandler: completion)
        }
    }

    func openImageFromClipboard() {
        refreshClipboardAvailability()
        guard clipboardContainsImage, let image = NSImage(pasteboard: .general) else {
            statusMessage = "No image found on the clipboard. Copy an image and try again."
            return
        }
        guard confirmClose() else { return }
        screenshot = image
        screenshotName = "Clipboard Image"
        editorPanel?.title = screenshotName
        requestedMode = nil
        captureError = nil
        screenRecordingPermissionMissing = false
        statusMessage = nil
        savedAnnotations = nil
        markup.reset()
        savedCropRect = markup.cropRect
        showFloatingEditor()
    }

    func writePreviewSnapshot(to url: URL) {
        guard let editorPanel, let content = editorPanel.contentView,
              let bitmap = content.bitmapImageRepForCachingDisplay(in: content.bounds) else { return }
        content.cacheDisplay(in: content.bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]) else { return }
        try? data.write(to: url, options: .atomic)
        let controls: [(String, NSWindow.ButtonType)] = [("close", .closeButton), ("minimize", .miniaturizeButton), ("zoom", .zoomButton)]
        let report = "bundle=\(Bundle.main.bundleIdentifier ?? "nil")\n" + controls.map { name, type in
            guard let button = editorPanel.standardWindowButton(type) else { return "\(name): missing" }
            return "\(name): hidden=\(button.isHiddenOrHasHiddenAncestor), frame=\(button.frame), parent=\(String(describing: button.superview?.bounds))"
        }.joined(separator: "\n")
        try? report.write(to: url.appendingPathExtension("controls.txt"), atomically: true, encoding: .utf8)
        if let screenshot,
           let export = ScreenshotExport.pngData(from: screenshot, annotations: markup.annotations, appearance: appearance, cropRect: markup.cropRect) {
            try? export.write(to: url.appendingPathExtension("rendered.png"), options: .atomic)
        }
    }

    func refreshRecaptureAvailability() async {
        var available: [CaptureMode:RecaptureAvailability] = [:]
        for mode in CaptureMode.allCases {
            if let target = recaptureSession.target(for:mode) {
                let value = (try? await captureService.availability(of:target)) ?? .unavailable
                if recaptureSession.target(for:mode) == target { available[mode] = value }
            }
        }
        recaptureAvailability = available
    }

    func perform(_ action: CaptureAction, timed: Bool = false) async {
        guard !isCapturing else { return }
        isCapturing = true
        defer { isCapturing = false }
        let previousMode = requestedMode
        let wasVisible = editorPanel?.isVisible == true
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        let displayID = (screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
        do {
            let source: CaptureSource
            if action.isRecapture {
                guard let target = recaptureSession.target(for:action.mode) else { return }
                let previouslyReady = recaptureAvailability[action.mode] == .ready
                let ready = try await captureService.availability(of:target)
                recaptureAvailability[action.mode] = ready
                guard ready == .ready else {
                    if previouslyReady { reportUnavailable(action.mode) }
                    return
                }
                source = .target(target)
            } else { source = .selection(action.mode,displayUUID:displayID.map(ScreenCaptureService.displayUUID)) }
            if hasUnsavedMarkup {
                let confirmed: Bool
                if let confirmDiscardHook { confirmed = await confirmDiscardHook() }
                else { confirmed = confirmClose() }
                guard confirmed else { return }
            }
            if let hideEditorHook { hideEditorHook() } else { editorPanel?.orderOut(nil) }
            let request = CaptureRequest(source:source,includeWindowShadow:preferences.bool(forKey:"includeWindowShadow"),delaySeconds:timed && !action.isRecapture ? 5:0)
            guard let result = try await captureService.capture(request) else {
                if wasVisible { revealEditor() }
                return
            }
            // Image and target are accepted together only after successful capture.
            screenshot = result.image
            screenshotName = result.name
            editorPanel?.title = screenshotName
            requestedMode = action.mode
            recaptureSession.recordSuccess(result.target)
            savedAnnotations = nil
            markup.reset()
            savedCropRect = markup.cropRect
            markup.activeArrowStyle = .solid; markup.activeTool = .arrow
            captureError = nil; screenRecordingPermissionMissing = false; statusMessage = nil
            if preferences.object(forKey:"rememberLastScreenshot") as? Bool ?? true {
                let saved = LastScreenshotStore.save(result.image,name:result.name)
                hasRememberedScreenshot = saved || LastScreenshotStore.hasImage
                if !saved { statusMessage = "Unable to remember the last screenshot." }
            }
            await refreshRecaptureAvailability()
            revealEditor()
            FeatureReviewSupport.recordCapture(result,action:action)
        } catch {
            requestedMode = previousMode
            if error is CancellationError { if wasVisible { revealEditor() }; return }
            if case ScreenCaptureService.Failure.targetUnavailable = error { reportUnavailable(action.mode) }
            else {
                screenRecordingPermissionMissing = (error as? ScreenCaptureService.Failure) == .permissionDenied
                let message = screenRecordingPermissionMissing
                    ? "Freeshots needs Screen Recording access to capture your screen. Allow it in System Settings, then try again."
                    : "Unable to capture the screen. Check Screen Recording access and try again."
                if screenshot == nil { captureError = message } else { statusMessage = message }
                if wasVisible || screenshot == nil { revealEditor() }
            }
        }
    }

    private func revealEditor() {
        if let showEditorHook { showEditorHook() } else { showFloatingEditor() }
    }
    private func reportUnavailable(_ mode: CaptureMode) {
        let message: String
        switch mode {
        case .area: message = "The previous area is unavailable. Use Capture Area to select it again."
        case .window: message = "The previous window is unavailable. Use Capture Window to select a window."
        case .display: message = "The previous screen is unavailable. Reconnect it or use Capture Display."
        }
        recaptureAvailability[mode] = .unavailable
        if screenshot == nil { captureError = message } else { statusMessage = message }
        revealEditor()
    }

    func copyScreenshot() {
        guard let screenshot, let data = ScreenshotExport.pngData(from: screenshot, annotations: markup.annotations, appearance: appearance, cropRect: markup.cropRect) else {
            statusMessage = "Unable to copy screenshot. Try again."
            return
        }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        if pasteboard.setData(data, forType: .png) {
            statusMessage = nil
            refreshClipboardAvailability()
        } else {
            statusMessage = "Unable to copy screenshot. Try again."
        }
    }

    func copyTextFromScreenshot() {
        guard let screenshot, !isRecognizingText else { return }
        let privacyMarks = markup.annotations.filter { $0.tool == .redact || $0.tool == .blur }
        let plainAppearance = ScreenshotAppearance(backdrop: .transparent, padding: 0, cornerRadius: 0,
                                                   backdropCornerRadius: 0, shadowEnabled: false,
                                                   shadowBlur: 0, shadowOpacity: 0, frame: .none,
                                                   aspectRatio: .original)
        guard let imageData = ScreenshotExport.pngData(from: screenshot, annotations: privacyMarks,
                                                       appearance: plainAppearance, cropRect: markup.cropRect) else {
            statusMessage = "Unable to recognize text. Try again."
            return
        }
        isRecognizingText = true
        statusMessage = "Analyzing screenshot…"
        Task {
            defer { isRecognizingText = false }
            do {
                let recognizedText = try await VisionTextRecognizer.recognize(imageData)
                guard !recognizedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    statusMessage = "No text found in this screenshot."
                    return
                }
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                if pasteboard.setString(recognizedText, forType: .string) {
                    statusMessage = nil
                } else {
                    statusMessage = "Unable to recognize text. Try again."
                }
            } catch {
                statusMessage = "Unable to recognize text. Try again."
            }
        }
    }

    func saveScreenshot() {
        guard let screenshot, let data = ScreenshotExport.pngData(from: screenshot, annotations: markup.annotations, appearance: appearance, cropRect: markup.cropRect) else {
            statusMessage = "Unable to save screenshot. Try again."
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = ScreenshotExport.filename(for: screenshotName)
        panel.canCreateDirectories = true
        let completion: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard response == .OK, let destination = panel.url else { return }
            do {
                try data.write(to: destination, options: .atomic)
                self?.screenshotName = destination.deletingPathExtension().lastPathComponent
                self?.editorPanel?.title = self?.screenshotName ?? destination.lastPathComponent
                self?.savedAnnotations = self?.markup.annotations
                self?.savedCropRect = self?.markup.cropRect
                self?.statusMessage = "Saved"
                if self?.preferences.object(forKey: "rememberLastScreenshot") as? Bool ?? true {
                    self?.preferences.set(self?.screenshotName, forKey: "lastScreenshotName")
                }
            } catch {
                self?.statusMessage = "Unable to save screenshot. Choose another location or try again."
            }
        }
        if let editorPanel, editorPanel.isVisible {
            panel.beginSheetModal(for: editorPanel, completionHandler: completion)
        } else {
            panel.begin(completionHandler: completion)
        }
    }

    func openScreenRecordingSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") else { return }
        editorPanel?.orderOut(nil)
        NSWorkspace.shared.open(url)
    }

    private func confirmClose() -> Bool {
        guard hasUnsavedMarkup else { return true }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Discard your edits?"
        alert.informativeText = "Your crop and markup changes will be lost."
        alert.addButton(withTitle: "Discard Changes")
        alert.addButton(withTitle: "Keep Editing")
        return alert.runModal() == .alertFirstButtonReturn
    }
}

private final class FloatingEditorPanel: NSPanel, NSWindowDelegate {
    var shouldCloseHandler: (() -> Bool)?
    var didCloseHandler: (() -> Void)?

    override func cancelOperation(_ sender: Any?) { close() }

    func windowShouldClose(_ sender: NSWindow) -> Bool { shouldCloseHandler?() ?? true }

    func windowWillClose(_ notification: Notification) { didCloseHandler?() }
}

enum ScreenshotExport {
    static var defaultName: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' h.mm.ss a"
        return "Screenshot \(formatter.string(from: .now))"
    }

    static func filename(for name: String) -> String {
        let cleanName = name
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(cleanName.isEmpty ? defaultName : cleanName).png"
    }

    static func capturedWindowName() -> String {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        guard let window = windows.first(where: {
            ($0[kCGWindowLayer as String] as? Int ?? 1) == 0 &&
            ($0[kCGWindowOwnerPID as String] as? pid_t) != ProcessInfo.processInfo.processIdentifier
        }) else { return defaultName }

        let app = (window[kCGWindowOwnerPID as String] as? pid_t)
            .flatMap(NSRunningApplication.init(processIdentifier:))
        let appWindowTitle = window[kCGWindowName as String] as? String
        let candidate = appWindowTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = candidate.flatMap { $0.isEmpty ? nil : $0 }
        let appName = app?.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines)
        return title ?? appName.flatMap { $0.isEmpty ? nil : $0 } ?? defaultName
    }

    static func pngData(from image: NSImage, annotations: [ScreenshotMark] = [], appearance: ScreenshotAppearance = .defaults,
                        cropRect: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)) -> Data? {
        ScreenshotRenderer.pngData(image: image, annotations: annotations, appearance: appearance, cropRect: cropRect)
    }
}

private enum LastScreenshotStore {
    private static let legacyImageKey = "lastScreenshot"
    private static let nameKey = "lastScreenshotName"

    private static var directoryURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Freeshots", isDirectory: true)
    }

    private static var imageURL: URL? {
        directoryURL?.appendingPathComponent("LastScreenshot.tiff", isDirectory: false)
    }

    static var hasImage: Bool {
        guard let imageURL else { return false }
        return FileManager.default.fileExists(atPath: imageURL.path)
    }

    static func load() -> (image: NSImage, name: String)? {
        guard let imageURL, let image = NSImage(contentsOf: imageURL) else { return nil }
        let name = UserDefaults.standard.string(forKey: nameKey) ?? ScreenshotExport.defaultName
        return (image, name)
    }

    @discardableResult
    static func save(_ image: NSImage, name: String) -> Bool {
        guard let imageURL, let data = image.tiffRepresentation else { return false }
        do {
            try FileManager.default.createDirectory(at: imageURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try data.write(to: imageURL, options: .atomic)
            UserDefaults.standard.set(name, forKey: nameKey)
            return true
        } catch {
            return false
        }
    }

    static func clear() {
        if let imageURL { try? FileManager.default.removeItem(at: imageURL) }
        UserDefaults.standard.removeObject(forKey: nameKey)
        UserDefaults.standard.removeObject(forKey: legacyImageKey)
    }
}

private struct CaptureMenu: View {
    let delegate: AppDelegate
    @Environment(CaptureCoordinator.self) private var coordinator
    @Environment(HotkeyCenter.self) private var hotkeys
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        menuContent
            .onAppear {
                coordinator.refreshClipboardAvailability()
                Task { await coordinator.refreshRecaptureAvailability() }
                delegate.setAboutWindowOpener { openWindow(id: "about") }
            }
    }

    @ViewBuilder
    private var menuContent: some View {
        Button("About Freeshots") { delegate.showAboutFreeshots(nil) }
        Divider()
        Button("Open Image…") { coordinator.openImage() }
            .keyboardShortcut("o", modifiers: .command)
        Button("Open from Clipboard") { coordinator.openImageFromClipboard() }
            .keyboardShortcut("o", modifiers: [.command, .shift])
            .disabled(!coordinator.clipboardContainsImage)
        Divider()
        Button("Capture Area") { open(.area) }.keyboardShortcut(hotkeys.bindings[.captureArea]?.binding?.keyboardShortcut)
        Button("Capture Window") { open(.window) }.keyboardShortcut(hotkeys.bindings[.captureWindow]?.binding?.keyboardShortcut)
        Button("Capture Display") { open(.display) }.keyboardShortcut(hotkeys.bindings[.captureDisplay]?.binding?.keyboardShortcut)
        Divider()
        ForEach(CaptureAction.allCases.filter(\.isRecapture)) { action in
            Button(action.title) { Task { await coordinator.perform(action) } }
                .keyboardShortcut(hotkeys.bindings[action]?.binding?.keyboardShortcut)
                .disabled(coordinator.isCapturing || coordinator.recaptureAvailability[action.mode] != .ready)
        }
        Divider()
        Button("Capture Area in 5 Seconds") { open(.area, timed: true) }
        Button("Capture Window in 5 Seconds") { open(.window, timed: true) }
        Button("Capture Display in 5 Seconds") { open(.display, timed: true) }
        Button("Copy Text from Screenshot") { coordinator.copyTextFromScreenshot() }
            .keyboardShortcut("c", modifiers: [.command, .shift])
            .disabled(coordinator.screenshot == nil)
        if (UserDefaults.standard.object(forKey: "rememberLastScreenshot") as? Bool ?? true), coordinator.hasRememberedScreenshot {
            Button("Show Last Screenshot") { coordinator.showLastScreenshot() }
        }
        Divider()
        Button("Settings…") { openSettings() }
            .keyboardShortcut(",", modifiers: .command)
        Divider()
        Button("Quit") { NSApp.terminate(nil) }
            .keyboardShortcut("q", modifiers: .command)
    }

    private func open(_ mode: CaptureMode, timed: Bool = false) {
        Task { await coordinator.perform(.capture(mode),timed:timed) }
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate {
    static private(set) var shared: AppDelegate?

    private var permissionWindow: NSWindow?
    private var aboutWindow: NSWindow?
    private var aboutWindowOpener: (() -> Void)?
    private var aboutPreviousActivationPolicy: NSApplication.ActivationPolicy?
    private var applicationMenuItem: NSMenuItem?

    override init() {
        super.init()
        Self.shared = self
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let previewCountdown = ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_COUNTDOWN"] == "1"
        if ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EDITOR"] != "1",
           !previewCountdown,
           !CGPreflightScreenCaptureAccess(),
           !UserDefaults.standard.bool(forKey: "permissionOnboardingSkipped") {
            showPermissionOnboarding()
        }
        if previewCountdown {
            NSApp.setActivationPolicy(.regular)
            let previewAppearance: NSAppearance.Name = ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_DARK"] == "1"
                ? .darkAqua
                : .aqua
            NSApp.appearance = NSAppearance(named: previewAppearance)
            if let screen = NSScreen.main ?? NSScreen.screens.first {
                CaptureCountdownOverlay.shared.showPreview(on: screen)
            }
            return
        }
        guard ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EDITOR"] == "1" else { return }
        NSApp.appearance = NSAppearance(named: ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_DARK"] == "1" ? .darkAqua : .aqua)
        let image = NSImage(size: NSSize(width: 1200, height: 760))
        image.lockFocus()
        NSColor(calibratedRed: 0.94, green: 0.96, blue: 0.98, alpha: 1).setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: 1200, height: 760)).fill()
        NSColor(calibratedRed: 0.30, green: 0.43, blue: 0.58, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 96, y: 106, width: 1008, height: 548), xRadius: 24, yRadius: 24).fill()
        NSColor.white.withAlphaComponent(0.88).setFill()
        NSBezierPath(roundedRect: NSRect(x: 152, y: 492, width: 896, height: 104), xRadius: 14, yRadius: 14).fill()
        NSBezierPath(roundedRect: NSRect(x: 152, y: 332, width: 430, height: 116), xRadius: 14, yRadius: 14).fill()
        NSBezierPath(roundedRect: NSRect(x: 618, y: 332, width: 430, height: 116), xRadius: 14, yRadius: 14).fill()
        NSBezierPath(roundedRect: NSRect(x: 152, y: 168, width: 896, height: 116), xRadius: 14, yRadius: 14).fill()
        image.unlockFocus()
        CaptureCoordinator.shared.screenshot = image
        if ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_APPEARANCE"] == "1" {
            CaptureCoordinator.shared.appearance.frame = .window
            CaptureCoordinator.shared.appearance.aspectRatio = .sixteenByNine
        }
        let coordinator = CaptureCoordinator.shared
        let page = ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_PAGE"] ?? ""
        if page.hasPrefix("presets"), page != "presets-empty" {
            try? coordinator.presets.save(name: "Documentation")
            coordinator.appearance = .init(backdrop: .lagoon, padding: 64, frame: .window)
            try? coordinator.presets.save(name: "Product Images")
            coordinator.appearance = .init(backdrop: .transparent, padding: 0, shadowEnabled: false)
            try? coordinator.presets.save(name: "Plain")
            if let first = coordinator.presets.presets.first { coordinator.presets.apply(id: first.id) }
        }
        coordinator.showFloatingEditor()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            if page == "recapture-ready" || page == "recapture-unavailable" { coordinator.seedRecapturePreview(ready:page == "recapture-ready") }
            if page == "recapture-shortcuts" || page == "recapture-shortcut-conflict" {
                if page == "recapture-shortcut-conflict" {
                    HotkeyCenter.shared.set(nil,for:.recaptureWindow)
                    HotkeyCenter.shared.set(ShortcutBinding.defaults[.captureArea],for:.recaptureArea)
                }
                FeatureReviewSupport.showSettings()
            }
            if page == "area-selection" || page == "area-selection-drag" { FeatureReviewSupport.show(AreaCaptureSelector.reviewView(adjustable:page == "area-selection"),title:"Area Selection",size:NSSize(width:640,height:400)) }
            if page == "window-selection" { FeatureReviewSupport.show(WindowCaptureSelector.reviewView(),title:"Window Selection",size:NSSize(width:640,height:400)) }
            if page == "presets-save" || page == "presets-name-error" { coordinator.requestPresetName(.save) }
            else if page == "presets-rename", let id = coordinator.presets.sourcePreset?.id { coordinator.requestPresetName(.rename(id)) }
            else if page.hasPrefix("presets") {
                if page == "presets-update" { coordinator.appearance.padding = 96 }
                if page == "presets-delete", let id = coordinator.presets.sourcePreset?.id { try? coordinator.presets.delete(id: id) }
                coordinator.presetsPresented = true
            }
        }
        if let snapshotPath = ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_SNAPSHOT"] {
            let snapshotDelay = Double(ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_SNAPSHOT_DELAY"] ?? "1.5") ?? 1.5
            DispatchQueue.main.asyncAfter(deadline: .now() + min(30,max(1.5,snapshotDelay))) {
                CaptureCoordinator.shared.writePreviewSnapshot(to: URL(fileURLWithPath: snapshotPath))
                for (index, window) in NSApp.windows.filter({ $0.isVisible && $0.contentView != nil }).enumerated() {
                    if let content = window.contentView, let rep = content.bitmapImageRepForCachingDisplay(in: content.bounds) {
                        content.cacheDisplay(in: content.bounds, to: rep)
                        let path = URL(fileURLWithPath: snapshotPath).deletingPathExtension().appendingPathExtension("surface-\(index).png")
                        try? rep.representation(using: .png, properties: [:])?.write(to: path)
                    }
                }
                let ids = NSApp.windows.filter(\.isVisible).compactMap { UInt32(exactly: $0.windowNumber) }.filter { $0 > 0 }
                let idsURL = URL(fileURLWithPath: snapshotPath).appendingPathExtension("window-ids.json")
                try? JSONEncoder().encode(ids).write(to: idsURL)
                Task { @MainActor in
                    if CGPreflightScreenCaptureAccess(), let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true) {
                        let ownIDs = Set(NSApp.windows.filter(\.isVisible).compactMap { UInt32(exactly: $0.windowNumber) })
                        for window in content.windows where ownIDs.contains(window.windowID) {
                            let configuration = SCScreenshotConfiguration()
                            configuration.showsCursor = false
                            configuration.ignoreShadows = true
                            if let output = try? await SCScreenshotManager.captureScreenshot(contentFilter: SCContentFilter(desktopIndependentWindow: window), configuration: configuration),
                               let image = output.sdrImage,
                               let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) {
                                let url = URL(fileURLWithPath: snapshotPath).deletingPathExtension().appendingPathExtension("native-\(window.windowID).png")
                                try? png.write(to: url)
                            }
                        }
                    }
                    if ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EXIT"] == "1" {
                        for window in NSApp.windows where window.sheetParent != nil { window.sheetParent?.endSheet(window) }
                        exit(0)
                    }
                }
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func showPermissionOnboarding() {
        NSApp.setActivationPolicy(.regular)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 280),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Screen Recording Access"
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 500, height: 280)
        window.contentMaxSize = NSSize(width: 500, height: 280)
        window.center()
        let hostingView = NSHostingView(rootView: PermissionOnboardingView(onFinish: { [weak self] skipped in
            if skipped { UserDefaults.standard.set(true, forKey: "permissionOnboardingSkipped") }
            self?.permissionWindow?.close()
            self?.permissionWindow = nil
            NSApp.setActivationPolicy(.accessory)
        }).appAppearance())
        hostingView.sizingOptions = []
        window.contentView = hostingView
        window.setContentSize(NSSize(width: 500, height: 280))
        permissionWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func showApplicationMenu() {
        if let applicationMenuItem {
            applicationMenuItem.isHidden = false
            return
        }

        let mainMenu = NSApp.mainMenu ?? NSMenu()
        let appMenuItem = mainMenu.items.first(where: { $0.title == "Freeshots" })
            ?? NSMenuItem(title: "Freeshots", action: nil, keyEquivalent: "")
        let appMenu = NSMenu(title: "Freeshots")
        let aboutItem = NSMenuItem(title: "About Freeshots", action: #selector(showAboutFreeshots(_:)), keyEquivalent: "")
        aboutItem.target = self
        appMenu.addItem(aboutItem)
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: "Hide Freeshots", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"))
        appMenu.addItem(NSMenuItem(title: "Quit Freeshots", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appMenuItem.submenu = appMenu
        if !mainMenu.items.contains(where: { $0 === appMenuItem }) {
            mainMenu.insertItem(appMenuItem, at: 0)
        }
        appMenuItem.isHidden = false
        NSApp.mainMenu = mainMenu
        applicationMenuItem = appMenuItem
    }

    @objc func showAboutFreeshots(_ sender: Any?) {
        prepareForAboutWindow()
        if let aboutWindowOpener {
            aboutWindowOpener()
        } else {
            // Keep the app-menu item functional before the status menu has
            // supplied SwiftUI's openWindow action.
            DispatchQueue.main.async { [weak self] in
                self?.presentAboutFreeshots()
            }
        }
    }

    func setAboutWindowOpener(_ opener: @escaping () -> Void) {
        aboutWindowOpener = opener
    }

    func aboutWindowDidClose() {
        guard aboutPreviousActivationPolicy == .accessory else { return }
        aboutPreviousActivationPolicy = nil
        NSApp.setActivationPolicy(.accessory)
        hideApplicationMenu()
        NSApp.hide(nil)
    }

    private func prepareForAboutWindow() {
        if aboutPreviousActivationPolicy == nil {
            aboutPreviousActivationPolicy = NSApp.activationPolicy()
        }
        NSApp.unhide(nil)
        NSApp.setActivationPolicy(.regular)
        showApplicationMenu()
        NSApp.activate(ignoringOtherApps: true)
    }

    private func presentAboutFreeshots() {
        if let aboutWindow {
            aboutWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        prepareForAboutWindow()
        let window = AboutFreeshotsWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 470),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "About Freeshots"
        window.isReleasedWhenClosed = false
        window.delegate = window
        window.didClose = { [weak self] in
            guard let self else { return }
            self.aboutWindow = nil
            self.aboutWindowDidClose()
        }
        window.contentMinSize = NSSize(width: 420, height: 470)
        window.contentMaxSize = NSSize(width: 420, height: 470)
        window.level = .floating
        let host = NSHostingView(rootView: AboutFreeshotsView())
        host.sizingOptions = []
        window.contentView = host
        window.center()
        aboutWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    func hideApplicationMenu() {
        applicationMenuItem?.isHidden = true
    }
}

@MainActor
private final class AboutFreeshotsWindow: NSWindow, NSWindowDelegate {
    var didClose: (() -> Void)?

    override func cancelOperation(_ sender: Any?) { close() }

    func windowWillClose(_ notification: Notification) { didClose?() }
}

private struct PermissionOnboardingView: View {
    let onFinish: (Bool) -> Void
    @State private var allowed = CGPreflightScreenCaptureAccess()

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: allowed ? "checkmark.shield.fill" : "rectangle.dashed")
                .font(.system(size: 36))
                .foregroundStyle(allowed ? Ink.accentText : Ink.warning)
            Text(allowed ? "Screen Recording is ready" : "Allow Screen Recording")
                .font(.title2.weight(.semibold))
            Text(allowed
                 ? "Freeshots can capture your screen."
                 : "Freeshots needs Screen Recording access to capture your screen. Allow it in System Settings, then return here. This window will continue automatically.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Skip for Now") { onFinish(true) }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                if !allowed {
                    Button("Open System Settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Button("Continue") { onFinish(false) }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .task {
            while !Task.isCancelled && !allowed {
                try? await Task.sleep(for: .seconds(1))
                allowed = CGPreflightScreenCaptureAccess()
                if allowed { onFinish(false) }
            }
        }
        .onDisappear { if !allowed { onFinish(true) } }
    }
}

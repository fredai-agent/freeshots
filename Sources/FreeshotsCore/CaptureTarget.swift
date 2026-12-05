import Foundation

public enum CaptureMode: CaseIterable, Identifiable, Hashable, Sendable {
    case area, window, display
    public var id: Self { self }
    public var title: String {
        switch self { case .area: "Capture Area"; case .window: "Capture Window"; case .display: "Capture Display" }
    }
}

public enum CaptureAction: String, CaseIterable, Codable, Sendable, Identifiable {
    case captureArea, captureWindow, captureDisplay, recaptureArea, recaptureWindow, recaptureScreen
    public var id: Self { self }
    public var mode: CaptureMode {
        switch self {
        case .captureArea, .recaptureArea: .area
        case .captureWindow, .recaptureWindow: .window
        case .captureDisplay, .recaptureScreen: .display
        }
    }
    public var isRecapture: Bool { identifier > 3 }
    public var identifier: UInt32 { UInt32(Self.allCases.firstIndex(of: self)! + 1) }
    public var storageKey: String {
        switch self { case .captureArea: "area"; case .captureWindow: "window"; case .captureDisplay: "display"; default: rawValue }
    }
    public var title: String {
        switch self { case .recaptureArea: "Recapture Area"; case .recaptureWindow: "Recapture Window"; case .recaptureScreen: "Recapture Screen"; default: mode.title }
    }
    public init?(identifier: UInt32) {
        guard identifier > 0, identifier <= Self.allCases.count else { return nil }
        self = Self.allCases[Int(identifier) - 1]
    }
    public static func capture(_ mode: CaptureMode) -> Self {
        switch mode { case .area: .captureArea; case .window: .captureWindow; case .display: .captureDisplay }
    }
}

public struct DisplayCaptureSnapshot: Equatable, Sendable {
    public let uuid: String
    public let bounds: CGRect
    public let scale: CGFloat
    public let rotation: Double
    public init(uuid: String, bounds: CGRect, scale: CGFloat, rotation: Double) {
        self.uuid = uuid; self.bounds = bounds; self.scale = scale; self.rotation = rotation
    }
    public static func find(uuid: String, in displays: [Self]) -> Self? { displays.first { $0.uuid == uuid } }
}

public enum DisplayPointScale {
    /// `backingScaleFactor` stays 2 for normal scaled modes, where the backing store is exactly twice the point size.
    /// Some external displays, including 4K TVs, report a factor that does not match `convertRectToBacking`.
    /// Capture must follow the backing store the user is looking at.
    public static func resolve(reported: CGFloat, pointSize: CGSize, backingSize: CGSize) -> CGFloat {
        guard reported.isFinite, reported > 0 else { return measured(pointSize: pointSize, backingSize: backingSize) ?? 1 }
        guard let widthScale = axis(backingSize.width, pointSize.width),
              let heightScale = axis(backingSize.height, pointSize.height) else { return reported }
        if abs(widthScale - reported) < 0.01, abs(heightScale - reported) < 0.01 { return reported }
        return max(widthScale, heightScale)
    }

    private static func measured(pointSize: CGSize, backingSize: CGSize) -> CGFloat? {
        guard let widthScale = axis(backingSize.width, pointSize.width),
              let heightScale = axis(backingSize.height, pointSize.height) else { return nil }
        return max(widthScale, heightScale)
    }

    private static func axis(_ backing: CGFloat, _ points: CGFloat) -> CGFloat? {
        guard points > 0, backing > 0, backing.isFinite, points.isFinite else { return nil }
        let scale = backing / points
        return scale.isFinite && scale > 0 ? scale : nil
    }
}

public struct AreaCaptureTarget: Equatable, Sendable {
    /// CoreGraphics desktop coordinates: top-left origin, measured in points.
    public let rect: CGRect
    public let displays: [DisplayCaptureSnapshot]
    public init(rect: CGRect, displays: [DisplayCaptureSnapshot]) { self.rect = rect; self.displays = displays }
    public func isAvailable(in current: [DisplayCaptureSnapshot]) -> Bool {
        let participating = current.filter { $0.bounds.intersects(rect) && !$0.bounds.intersection(rect).isEmpty }
        return !displays.isEmpty && participating.count == displays.count && displays.allSatisfy { participating.contains($0) }
    }
}

public struct WindowCaptureTarget: Equatable, Sendable {
    public let windowID: UInt32
    public let ownerPID: Int32
    public let ownerLaunchDate: Date
    public init(windowID: UInt32, ownerPID: Int32, ownerLaunchDate: Date) {
        self.windowID = windowID; self.ownerPID = ownerPID; self.ownerLaunchDate = ownerLaunchDate
    }
    public func matches(windowID: UInt32, ownerPID: Int32, ownerLaunchDate: Date) -> Bool {
        self.windowID == windowID && self.ownerPID == ownerPID && self.ownerLaunchDate == ownerLaunchDate
    }
}

public enum CaptureTarget: Equatable, Sendable {
    case area(AreaCaptureTarget), window(WindowCaptureTarget), screen(displayUUID: String)
    public var mode: CaptureMode {
        switch self { case .area: .area; case .window: .window; case .screen: .display }
    }
}

public struct RecaptureSession: Sendable {
    private var targets: [CaptureMode: CaptureTarget] = [:]
    public init() {}
    public mutating func recordSuccess(_ target: CaptureTarget) { targets[target.mode] = target }
    public func target(for mode: CaptureMode) -> CaptureTarget? { targets[mode] }
}

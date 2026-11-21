import Foundation

public enum AreaRasterError: Error { case invalidRegion }

public struct AreaRasterSlice: Equatable, Sendable {
    public let displayUUID: String
    public let sourceRect: CGRect
    public let destinationRect: CGRect
}

public struct AreaRasterLayout: Sendable {
    public let scale: CGFloat
    public let pixelBounds: CGRect
    public let slices: [AreaRasterSlice]
    public init(rect: CGRect, displays: [DisplayCaptureSnapshot]) throws {
        let participating = displays.filter { $0.bounds.intersects(rect) && !$0.bounds.intersection(rect).isEmpty }
        guard !rect.isNull, !rect.isInfinite, rect.width > 0, rect.height > 0,
              [rect.minX,rect.minY,rect.maxX,rect.maxY].allSatisfy(\.isFinite),
              let scale = participating.map(\.scale).max(), scale.isFinite, scale > 0 else { throw AreaRasterError.invalidRegion }
        self.scale = scale
        let left = floor(rect.minX * scale), top = floor(rect.minY * scale)
        pixelBounds = CGRect(x: left, y: top, width: ceil(rect.maxX * scale) - left, height: ceil(rect.maxY * scale) - top)
        slices = participating.map { display in
            let part = display.bounds.intersection(rect)
            return AreaRasterSlice(displayUUID: display.uuid,
                sourceRect: part.offsetBy(dx: -display.bounds.minX, dy: -display.bounds.minY),
                destinationRect: CGRect(x: part.minX * scale - left, y: part.minY * scale - top,
                    width: part.width * scale, height: part.height * scale))
        }
    }
}

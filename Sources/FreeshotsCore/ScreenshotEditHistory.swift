import Foundation

public struct ScreenshotEditState: Equatable, Sendable {
    public var annotations: [ScreenshotMark]
    public var cropRect: CGRect
    public var appearance: ScreenshotAppearance
    public var sourcePresetID: UUID?
    public init(annotations: [ScreenshotMark], cropRect: CGRect, appearance: ScreenshotAppearance, sourcePresetID: UUID?) {
        self.annotations = annotations; self.cropRect = cropRect
        self.appearance = appearance; self.sourcePresetID = sourcePresetID
    }
}

public struct ScreenshotEditHistory: Sendable {
    private var undoStates: [ScreenshotEditState] = []
    private var redoStates: [ScreenshotEditState] = []
    public init() {}
    public var canUndo: Bool { !undoStates.isEmpty }
    public var canRedo: Bool { !redoStates.isEmpty }
    public mutating func record(_ previous: ScreenshotEditState) {
        undoStates.append(previous)
        redoStates.removeAll()
    }
    public mutating func undo(current: ScreenshotEditState) -> ScreenshotEditState? {
        guard let previous = undoStates.popLast() else { return nil }
        redoStates.append(current)
        return previous
    }
    public mutating func redo(current: ScreenshotEditState) -> ScreenshotEditState? {
        guard let next = redoStates.popLast() else { return nil }
        undoStates.append(current)
        return next
    }
    public mutating func reset() { undoStates.removeAll(); redoStates.removeAll() }
}

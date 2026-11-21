import Foundation
import Testing
@testable import FreeshotsCore

@Test func newEditInvalidatesRedo() {
    let before = ScreenshotEditState(annotations: [], cropRect: CGRect(x: 0, y: 0, width: 1, height: 1), appearance: .defaults, sourcePresetID: nil)
    var styled = before
    styled.appearance.padding = 96
    var history = ScreenshotEditHistory()
    history.record(before)
    #expect(history.undo(current: styled) == before)
    #expect(history.redo(current: before) == styled)
    _ = history.undo(current: styled)
    history.record(before)
    #expect(!history.canRedo)
}

import Foundation
import Testing
import FreeshotsCore
@testable import Freeshots

@MainActor @Test func interleavedScreenshotHistory() {
    let doc = MarkupDocument()
    let id = UUID()
    doc.setAppearance(.init(padding: 96), sourcePresetID: id)
    doc.add(.init(tool: .arrow, start: .zero, end: .init(x: 1, y: 1)))
    doc.beginCrop()
    doc.updateCropDraft(.init(x: 0.1, y: 0.1, width: 0.5, height: 0.5))
    doc.applyCrop()
    doc.undo()
    #expect(doc.cropRect == CGRect(x: 0, y: 0, width: 1, height: 1))
    #expect(doc.annotations.count == 1)
    doc.undo()
    #expect(doc.annotations.isEmpty)
    #expect(doc.appearance.padding == 96)
    doc.undo()
    #expect(doc.appearance == .defaults)
    #expect(doc.sourcePresetID == nil)
    doc.redo()
    #expect(doc.sourcePresetID == id)
}

@MainActor @Test func appearanceDragCoalesces() {
    let doc = MarkupDocument()
    doc.beginAppearanceChange()
    for value in 1...10 { doc.setAppearance(.init(padding: Double(value * 8)), sourcePresetID: nil) }
    doc.endAppearanceChange()
    doc.undo()
    #expect(doc.appearance == .defaults)
    #expect(!doc.canUndo)
    doc.beginAppearanceChange()
    doc.endAppearanceChange()
    #expect(!doc.canUndo)
}

@MainActor @Test func imageResetPreservesWorkingAppearance() {
    let doc = MarkupDocument()
    let id = UUID(), generation = doc.editorGeneration
    doc.setAppearance(.init(padding: 96), sourcePresetID: id)
    doc.reset()
    #expect(doc.editorGeneration != generation)
    #expect(doc.sourcePresetID == id)
    #expect(doc.appearance.padding == 96)
    #expect(!doc.canUndo && doc.annotations.isEmpty)
}

@MainActor @Test func workingAppearancePersistsOnUndo() {
    let doc = MarkupDocument()
    var changes: [ScreenshotAppearance] = []
    doc.onWorkingAppearanceChange = { appearance, _ in changes.append(appearance) }
    doc.setAppearance(.init(padding: 96), sourcePresetID: nil)
    changes.removeAll()
    doc.undo()
    #expect(changes == [.defaults])
}

import Foundation
import Testing
import FreeshotsCore
@testable import Freeshots

@MainActor private final class PresetMemoryStore: AppearancePresetStoring {
    var value = AppearancePresetPayload()
    var fails = false
    func load() throws -> AppearancePresetPayload { value }
    func save(_ payload: AppearancePresetPayload) throws {
        if fails { throw CocoaError(.fileWriteNoPermission) }
        value = payload
    }
}

@MainActor @Test func applyDoesNotMutateLibrary() throws {
    let doc = MarkupDocument(), store = PresetMemoryStore()
    let preset = AppearancePreset(name: "Plain", appearance: .init(padding: 0))
    store.value.presets = [preset]
    let controller = AppearancePresetController(store: store, document: doc)
    controller.load()
    doc.add(.init(tool: .arrow, start: .zero, end: .init(x: 1, y: 1)))
    let marks = doc.annotations
    controller.apply(id: preset.id)
    #expect(store.value.presets == [preset])
    #expect(doc.annotations == marks && doc.appearance.padding == 0)
    doc.undo()
    #expect(doc.appearance == .defaults && doc.annotations == marks)
}

@MainActor @Test func activePresetUsesIdentityAndValues() throws {
    let doc = MarkupDocument(), store = PresetMemoryStore()
    let controller = AppearancePresetController(store: store, document: doc)
    controller.load()
    try controller.save(name: "One")
    let id = try #require(controller.activePresetID)
    try controller.save(name: "Two")
    controller.apply(id: id)
    try controller.rename(id: id, name: "Renamed")
    #expect(controller.activePresetID == id)
    doc.setAppearance(.init(padding: 96), sourcePresetID: id)
    #expect(controller.activePresetID == nil && controller.canUpdateSource)
    doc.setAppearance(.defaults, sourcePresetID: id)
    #expect(controller.activePresetID == id)
    doc.setSourcePresetWithoutHistory(nil)
    #expect(controller.activePresetID == nil)
}

@MainActor @Test func libraryWritesBeforePublishing() throws {
    let doc = MarkupDocument(), store = PresetMemoryStore()
    let controller = AppearancePresetController(store: store, document: doc)
    controller.load()
    try controller.save(name: "Original")
    let id = try #require(controller.activePresetID), original = controller.presets
    store.fails = true
    #expect(throws: (any Error).self) { try controller.save(name: "Another") }
    #expect(throws: (any Error).self) { try controller.rename(id: id, name: "Changed") }
    #expect(throws: (any Error).self) { try controller.delete(id: id) }
    doc.setAppearance(.init(padding: 96), sourcePresetID: id)
    #expect(throws: (any Error).self) { try controller.update(id: id) }
    #expect(controller.presets == original)
    store.fails = false
    try controller.delete(id: id)
    store.fails = true
    #expect(throws: (any Error).self) { try controller.undoLibraryChange() }
    #expect(controller.presets.isEmpty && controller.canUndoLibraryChange)
}

@MainActor @Test func deleteUndoCannotStealAnotherImage() throws {
    let doc = MarkupDocument(), store = PresetMemoryStore()
    let controller = AppearancePresetController(store: store, document: doc)
    controller.load()
    try controller.save(name: "Docs")
    let id = try #require(doc.sourcePresetID)
    try controller.delete(id: id)
    doc.reset()
    try controller.undoLibraryChange()
    #expect(controller.presets.count == 1 && doc.sourcePresetID == nil)
    #expect(doc.appearance == .defaults)
}

@MainActor @Test func deleteUndoRestoresUnchangedSource() throws {
    let doc = MarkupDocument(), store = PresetMemoryStore()
    let controller = AppearancePresetController(store: store, document: doc)
    controller.load()
    try controller.save(name: "Docs")
    let id = try #require(doc.sourcePresetID)
    try controller.delete(id: id)
    #expect(doc.sourcePresetID == nil)
    try controller.undoLibraryChange()
    #expect(controller.activePresetID == id)
}

@MainActor @Test func updateUndoLeavesWorkingAppearance() throws {
    let doc = MarkupDocument(), store = PresetMemoryStore()
    let controller = AppearancePresetController(store: store, document: doc)
    controller.load()
    try controller.save(name: "Docs")
    let id = try #require(doc.sourcePresetID)
    doc.setAppearance(.init(padding: 96), sourcePresetID: id)
    try controller.update(id: id)
    #expect(controller.activePresetID == id)
    try controller.undoLibraryChange()
    #expect(doc.appearance.padding == 96 && controller.activePresetID == nil)
    #expect(controller.presets[0].appearance.padding == 32)
}

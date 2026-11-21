import Foundation
import Observation
import FreeshotsCore

@Observable
final class AppearancePresetController {
    private(set) var presets: [AppearancePreset] = []
    private(set) var loadError: String?
    private(set) var libraryMessage: String?
    private var undoChange: LibraryChange?
    private let store: any AppearancePresetStoring
    let document: MarkupDocument

    private struct LibraryChange {
        let previous: [AppearancePreset]
        let deletedSource: UUID?
        let generation: UUID
        let revision: UInt64
        let source: UUID?
    }

    init(store: any AppearancePresetStoring, document: MarkupDocument) {
        self.store = store
        self.document = document
    }

    var activePresetID: UUID? {
        presets.first { $0.id == document.sourcePresetID && $0.appearance == document.appearance }?.id
    }
    var sourcePreset: AppearancePreset? { presets.first { $0.id == document.sourcePresetID } }
    var canUpdateSource: Bool { sourcePreset.map { $0.appearance != document.appearance } ?? false }
    var canUndoLibraryChange: Bool { undoChange != nil }

    func load() {
        do { presets = try store.load().presets; loadError = nil }
        catch { loadError = "Unable to load saved presets." }
    }

    func save(name: String) throws {
        let name = try AppearancePreset.validatedName(name, existing: presets)
        let preset = AppearancePreset(name: name, appearance: document.appearance)
        try persist(presets + [preset])
        undoChange = nil
        libraryMessage = nil
        document.setSourcePresetWithoutHistory(preset.id)
    }

    func apply(id: UUID) {
        guard loadError == nil, let preset = presets.first(where: { $0.id == id }) else { return }
        document.endAppearanceChange()
        document.setAppearance(preset.appearance, sourcePresetID: id)
    }

    func update(id: UUID) throws {
        guard document.sourcePresetID == id, canUpdateSource,
              let index = presets.firstIndex(where: { $0.id == id }) else { return }
        var next = presets
        next[index].appearance = document.appearance
        try changeLibrary(next, message: "Preset updated")
    }

    func rename(id: UUID, name: String) throws {
        guard let index = presets.firstIndex(where: { $0.id == id }) else { return }
        let name = try AppearancePreset.validatedName(name, existing: presets, excluding: id)
        var next = presets
        next[index].name = name
        try changeLibrary(next, message: "Preset renamed")
    }

    func delete(id: UUID) throws {
        guard presets.contains(where: { $0.id == id }) else { return }
        let previous = presets
        let deletedSource = document.sourcePresetID == id ? id : nil
        try persist(presets.filter { $0.id != id })
        if deletedSource != nil { document.setSourcePresetWithoutHistory(nil) }
        remember(previous, deletedSource: deletedSource)
        libraryMessage = "Preset deleted"
    }

    func undoLibraryChange() throws {
        guard let undoChange else { return }
        try persist(undoChange.previous)
        if let source = undoChange.deletedSource,
           document.editorGeneration == undoChange.generation,
           document.appearanceRevision == undoChange.revision,
           document.sourcePresetID == undoChange.source {
            document.setSourcePresetWithoutHistory(source)
        }
        self.undoChange = nil
        libraryMessage = nil
    }

    private func persist(_ next: [AppearancePreset]) throws {
        guard loadError == nil else { throw CocoaError(.fileReadCorruptFile) }
        try store.save(.init(presets: next))
        presets = next
    }

    private func changeLibrary(_ next: [AppearancePreset], message: String) throws {
        let previous = presets
        try persist(next)
        remember(previous, deletedSource: nil)
        libraryMessage = message
    }

    private func remember(_ previous: [AppearancePreset], deletedSource: UUID?) {
        undoChange = .init(previous: previous, deletedSource: deletedSource,
            generation: document.editorGeneration, revision: document.appearanceRevision, source: document.sourcePresetID)
    }
}

import AppKit
import SwiftUI
import FreeshotsCore
import FreeshotsRendering

enum PresetNamingRequest: Identifiable {
    case save, rename(UUID)
    var id: String { switch self { case .save: "save"; case .rename(let id): id.uuidString } }
}

struct AppearancePresetsView: View {
    let controller: AppearancePresetController
    let hasImage: Bool
    let onRequestName: (PresetNamingRequest) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Appearance Presets").font(.headline)
            if let loadError = controller.loadError {
                Text(loadError).foregroundStyle(.secondary)
                Button("Try Again") { controller.load() }
            } else if controller.presets.isEmpty {
                Text("No saved presets").font(.body.weight(.medium))
                Text("Save this screenshot’s appearance to use it again.").foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(controller.presets) { preset in
                          HStack(spacing: 4) {
                            Button {
                                controller.apply(id: preset.id)
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    PresetAppearancePreview(appearance: preset.appearance)
                                        .frame(width: 56, height: 40).accessibilityHidden(true)
                                    Text(preset.name).lineLimit(1).help(preset.name)
                                    Spacer(minLength: 4)
                                    Image(systemName: "checkmark").opacity(controller.activePresetID == preset.id ? 1 : 0)
                                }
                                .padding(4).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(!hasImage)
                            .accessibilityLabel(preset.name)
                            .accessibilityAddTraits(controller.activePresetID == preset.id ? .isSelected : [])
                            .contextMenu {
                                if controller.document.sourcePresetID == preset.id {
                                    Button("Update Preset") { perform { try controller.update(id: preset.id) } }
                                        .disabled(!hasImage || !controller.canUpdateSource)
                                }
                                Button("Rename Preset…") { onRequestName(.rename(preset.id)) }
                                Button("Delete Preset") { perform { try controller.delete(id: preset.id) } }
                            }
                            Menu {
                                if controller.document.sourcePresetID == preset.id {
                                    Button("Update Preset") { perform { try controller.update(id: preset.id) } }
                                        .disabled(!hasImage || !controller.canUpdateSource)
                                }
                                Button("Rename Preset…") { onRequestName(.rename(preset.id)) }
                                Button("Delete Preset") { perform { try controller.delete(id: preset.id) } }
                            } label: { Image(systemName: "ellipsis") }
                            .menuStyle(.borderlessButton).fixedSize()
                            .help("Rename or delete \(preset.name)")
                            .accessibilityLabel("Actions for \(preset.name)")
                          }
                        }
                    }
                }
                .frame(height: min(CGFloat(controller.presets.count) * 52, 312))
            }
            Divider()
            Button("Save Appearance Preset…") { onRequestName(.save) }
                .disabled(!hasImage || controller.loadError != nil)
            if let source = controller.sourcePreset {
                Button("Update Preset") { perform { try controller.update(id: source.id) } }
                    .disabled(!hasImage || !controller.canUpdateSource)
                Button("Rename Preset…") { onRequestName(.rename(source.id)) }
                Button("Delete Preset") { perform { try controller.delete(id: source.id) } }
            }
            if let error { Text(error).foregroundStyle(.red).accessibilityAddTraits(.updatesFrequently) }
            if controller.canUndoLibraryChange {
                HStack {
                    Text(controller.libraryMessage ?? "Preset changed").foregroundStyle(.secondary)
                    Spacer()
                    Button("Undo") { perform { try controller.undoLibraryChange() } }
                        .accessibilityLabel("Undo Preset Change").help("Undo the last saved preset change")
                }
            }
        }
        .font(.system(size: 13))
        .padding(16)
        .frame(width: 300, alignment: .leading)
        .buttonStyle(.borderless)
        .tint(.primary)
    }

    private func perform(_ action: () throws -> Void) {
        do { try action(); error = nil }
        catch { self.error = "Unable to save presets. Try again." }
    }
}

private struct PresetAppearancePreview: View {
    let appearance: ScreenshotAppearance
    private static let artwork: NSImage = {
        let image = NSImage(size: NSSize(width: 320, height: 200))
        image.lockFocus()
        NSColor.systemGray.withAlphaComponent(0.2).setFill()
        NSBezierPath(rect: CGRect(x: 0, y: 0, width: 320, height: 200)).fill()
        NSColor.systemGray.setFill()
        NSBezierPath(roundedRect: CGRect(x: 32, y: 32, width: 256, height: 136), xRadius: 12, yRadius: 12).fill()
        image.unlockFocus()
        return image
    }()
    var body: some View { ScreenshotArtworkView(image: Self.artwork, appearance: appearance) }
}

struct PresetNamingSheet: View {
    let request: PresetNamingRequest
    let controller: AppearancePresetController
    @Environment(\.dismiss) private var dismiss
    @FocusState private var nameFocused: Bool
    @State private var name = ""
    @State private var error: String?
    private var isRename: Bool { if case .rename = request { true } else { false } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isRename ? "Rename Preset" : "Save Appearance Preset").font(.headline)
            TextField("Name", text: $name).textFieldStyle(.roundedBorder)
                .focused($nameFocused).onSubmit(submit).accessibilityLabel("Preset name")
            if let error { Text(error).foregroundStyle(.red).accessibilityAddTraits(.updatesFrequently) }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(isRename ? "Rename" : "Save", action: submit).keyboardShortcut(.defaultAction)
            }
        }
        .padding(20).frame(width: 360)
        .task {
            if case .rename(let id) = request { name = controller.presets.first { $0.id == id }?.name ?? "" }
            if ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_PAGE"] == "presets-name-error" {
                name = "Documentation"; error = "A preset with this name already exists."
            }
            nameFocused = true
        }
    }
    private func submit() {
        do {
            switch request {
            case .save: try controller.save(name: name)
            case .rename(let id): try controller.rename(id: id, name: name)
            }
            dismiss()
        } catch let error as PresetNameError { self.error = error.localizedDescription }
        catch { self.error = "Unable to save presets. Try again." }
    }
}

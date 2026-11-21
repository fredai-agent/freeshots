import SwiftUI
import FreeshotsCore

@MainActor
final class EditorMenuState: ObservableObject {
    static let shared = EditorMenuState()
    @Published var hasImage = false
    @Published var isCapturing = false
    @Published var recaptureReady: Set<CaptureMode> = []
    @Published var shortcutBindings: [CaptureAction:ShortcutSlot] = [:]
}

struct EditorMenuCommands: Commands {
    let coordinator: CaptureCoordinator
    let hasImage: Bool
    let recaptureReady: Set<CaptureMode>
    let isCapturing: Bool
    let shortcutBindings: [CaptureAction:ShortcutSlot]
    var body: some Commands {
        CommandGroup(after: .newItem) {
            ForEach(CaptureAction.allCases.filter(\.isRecapture)) { action in
                Button(action.title) { Task { await coordinator.perform(action) } }
                    .keyboardShortcut(shortcutBindings[action]?.binding?.keyboardShortcut)
                    .disabled(isCapturing || !recaptureReady.contains(action.mode))
            }
        }
        CommandMenu("Format") {
            Button("Appearance Presets") { coordinator.presetsPresented = true }
            Button("Save Appearance Preset…") { coordinator.requestPresetName(.save) }.disabled(!hasImage)
        }
    }
}

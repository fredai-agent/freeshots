import SwiftUI

@MainActor
final class EditorMenuState: ObservableObject {
    static let shared = EditorMenuState()
    @Published var hasImage = false
}

struct EditorMenuCommands: Commands {
    let coordinator: CaptureCoordinator
    let hasImage: Bool
    var body: some Commands {
        CommandMenu("Format") {
            Button("Appearance Presets") { coordinator.presetsPresented = true }
            Button("Save Appearance Preset…") { coordinator.requestPresetName(.save) }.disabled(!hasImage)
        }
    }
}

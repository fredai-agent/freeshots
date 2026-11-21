import Foundation

public struct AppearancePreset: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var appearance: ScreenshotAppearance

    public init(id: UUID = UUID(), name: String, appearance: ScreenshotAppearance) {
        self.id = id
        self.name = name
        self.appearance = appearance
    }

    public static func validatedName(_ proposed: String, existing: [Self], excluding id: UUID? = nil) throws -> String {
        let name = proposed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw PresetNameError.empty }
        guard name.count <= 60 else { throw PresetNameError.tooLong }
        guard !existing.contains(where: { $0.id != id && $0.name.compare(name, options: .caseInsensitive) == .orderedSame }) else {
            throw PresetNameError.duplicate
        }
        return name
    }
}

public struct AppearancePresetPayload: Codable, Equatable, Sendable {
    public var version: Int
    public var presets: [AppearancePreset]
    public init(version: Int = 1, presets: [AppearancePreset] = []) {
        self.version = version
        self.presets = presets
    }

    public func validate() throws {
        guard version == 1, Set(presets.map(\.id)).count == presets.count else { throw CocoaError(.fileReadCorruptFile) }
        for preset in presets {
            guard try AppearancePreset.validatedName(preset.name, existing: presets, excluding: preset.id) == preset.name else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let value = preset.appearance
            guard (0...240).contains(value.padding), (0...64).contains(value.cornerRadius),
                  (0...64).contains(value.backdropCornerRadius), (0...64).contains(value.shadowBlur),
                  (0...0.8).contains(value.shadowOpacity) else { throw CocoaError(.fileReadCorruptFile) }
        }
    }
}

public enum PresetNameError: Error, Equatable, LocalizedError {
    case empty, tooLong, duplicate
    public var errorDescription: String? {
        switch self {
        case .empty: "Enter a preset name."
        case .tooLong: "Use 60 characters or fewer."
        case .duplicate: "A preset with this name already exists."
        }
    }
}

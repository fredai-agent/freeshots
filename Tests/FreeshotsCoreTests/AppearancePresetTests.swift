import Foundation
import Testing
@testable import FreeshotsCore

@Test func presetRoundTrip() throws {
    let appearance = ScreenshotAppearance(backdrop: .roseDots, padding: 96, cornerRadius: 32,
        backdropCornerRadius: 40, shadowEnabled: false, shadowBlur: 48, shadowOpacity: 0.7,
        frame: .phone, aspectRatio: .square)
    let payload = AppearancePresetPayload(presets: [.init(name: "Docs", appearance: appearance)])
    let data = try JSONEncoder().encode(payload)
    #expect(try JSONDecoder().decode(AppearancePresetPayload.self, from: data) == payload)
    let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    let preset = try #require((object["presets"] as? [[String: Any]])?.first)
    #expect(Set(preset.keys) == ["id", "name", "appearance"])
}

@Test func presetNameRules() throws {
    let docs = AppearancePreset(name: "Docs", appearance: .defaults)
    #expect(try AppearancePreset.validatedName("  New  ", existing: [docs]) == "New")
    #expect(try AppearancePreset.validatedName("docs", existing: [docs], excluding: docs.id) == "docs")
    #expect(throws: PresetNameError.empty) { try AppearancePreset.validatedName(" \n", existing: []) }
    #expect(throws: PresetNameError.tooLong) { try AppearancePreset.validatedName(String(repeating: "👨‍👩‍👧‍👦", count: 61), existing: []) }
    #expect(try AppearancePreset.validatedName(String(repeating: "é", count: 60), existing: []).count == 60)
    #expect(throws: PresetNameError.duplicate) { try AppearancePreset.validatedName("DOCS", existing: [docs]) }
}

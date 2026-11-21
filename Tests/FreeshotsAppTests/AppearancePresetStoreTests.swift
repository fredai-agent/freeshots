import Foundation
import Testing
import FreeshotsCore
@testable import Freeshots

@MainActor @Test func storeRetainsCorruptAndFutureData() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("presets.json")
    for text in ["broken", "{\"version\":99,\"presets\":[]}"] {
        let bytes = Data(text.utf8)
        try bytes.write(to: url)
        let store = AppearancePresetStore(url: url)
        #expect(throws: (any Error).self) { try store.load() }
        #expect(throws: (any Error).self) { try store.save(.init()) }
        #expect(try Data(contentsOf: url) == bytes)
    }
}

@MainActor @Test func storePreservesPreviousOnWriteFailure() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("presets.json")
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
    let store = AppearancePresetStore(url: url)
    #expect(try store.load().presets.isEmpty)
    let original = AppearancePresetPayload(presets: [.init(name: "Original", appearance: .defaults)])
    try store.save(original)
    let bytes = try Data(contentsOf: url)
    let failing = AppearancePresetStore(url: url, write: { _, _ in throw CocoaError(.fileWriteNoPermission) })
    #expect(try failing.load() == original)
    #expect(throws: (any Error).self) { try failing.save(.init()) }
    #expect(try Data(contentsOf: url) == bytes)
    #expect(try failing.load() == original)
}

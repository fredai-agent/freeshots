import Foundation
import FreeshotsCore

@MainActor
protocol AppearancePresetStoring {
    func load() throws -> AppearancePresetPayload
    func save(_ payload: AppearancePresetPayload) throws
}

final class AppearancePresetStore: AppearancePresetStoring {
    static var defaultURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Freeshots/AppearancePresets.json")
    }
    private let url: URL
    private let write: (Data, URL) throws -> Void
    private var successfullyLoaded = false

    init(url: URL = AppearancePresetStore.defaultURL, write: @escaping (Data, URL) throws -> Void = {
        try $0.write(to: $1, options: .atomic)
    }) {
        self.url = url
        self.write = write
    }

    func load() throws -> AppearancePresetPayload {
        successfullyLoaded = false
        let payload: AppearancePresetPayload
        if FileManager.default.fileExists(atPath: url.path) {
            payload = try JSONDecoder().decode(AppearancePresetPayload.self, from: Data(contentsOf: url))
            try payload.validate()
        } else {
            payload = .init()
        }
        successfullyLoaded = true
        return payload
    }

    func save(_ payload: AppearancePresetPayload) throws {
        guard successfullyLoaded else { throw CocoaError(.fileReadCorruptFile) }
        try payload.validate()
        let data = try JSONEncoder().encode(payload)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try write(data, url)
    }
}

import Foundation

public final class FocusSettingsStore: @unchecked Sendable {
    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public func load() throws -> FocusSettings {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return FocusSettings()
        }
        return try decoder.decode(FocusSettings.self, from: Data(contentsOf: fileURL))
    }

    public func loadAndMigrate() throws -> FocusSettings {
        let settings = try load()
        try save(settings)
        return settings
    }

    public func save(_ settings: FocusSettings) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        try encoder.encode(settings).write(to: fileURL, options: .atomic)
    }
}

import Foundation

public final class FocusSettingsStore: @unchecked Sendable {
    private let fileURL: URL
    private let backupURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(fileURL: URL) {
        self.fileURL = fileURL
        backupURL = fileURL.appendingPathExtension("backup")
    }

    public func load() throws -> FocusSettings {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return try loadBackup() ?? FocusSettings()
        }
        let data = try Data(contentsOf: fileURL)
        do {
            let settings = try decoder.decode(FocusSettings.self, from: data)
            if FileManager.default.fileExists(atPath: backupURL.path) == false {
                try? data.write(to: backupURL, options: .atomic)
            }
            return settings
        } catch {
            guard let recovered = try loadBackup() else { throw error }
            try? encoder.encode(recovered).write(to: fileURL, options: .atomic)
            return recovered
        }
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
        let data = try encoder.encode(settings)
        try data.write(to: fileURL, options: .atomic)
        try data.write(to: backupURL, options: .atomic)
    }

    private func loadBackup() throws -> FocusSettings? {
        guard FileManager.default.fileExists(atPath: backupURL.path) else { return nil }
        return try decoder.decode(
            FocusSettings.self,
            from: Data(contentsOf: backupURL)
        )
    }
}

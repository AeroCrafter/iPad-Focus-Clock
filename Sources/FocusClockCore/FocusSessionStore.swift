import Foundation

public final class FocusSessionStore: @unchecked Sendable {
    private let fileURL: URL
    private let backupURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL) {
        self.fileURL = fileURL
        backupURL = fileURL.appendingPathExtension("backup")
        encoder = JSONEncoder()
        decoder = JSONDecoder()
    }

    public func load() throws -> [FocusSession] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return try loadBackup() ?? []
        }
        let data = try Data(contentsOf: fileURL)
        do {
            let sessions = try decoder.decode([FocusSession].self, from: data)
            if FileManager.default.fileExists(atPath: backupURL.path) == false {
                try? data.write(to: backupURL, options: .atomic)
            }
            return sessions
        } catch {
            guard let recovered = try loadBackup() else { throw error }
            try? encoder.encode(recovered).write(to: fileURL, options: .atomic)
            return recovered
        }
    }

    public func save(_ sessions: [FocusSession]) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        let data = try encoder.encode(sessions)
        try data.write(to: fileURL, options: .atomic)
        try data.write(to: backupURL, options: .atomic)
    }

    public func append(_ session: FocusSession) throws {
        var sessions = try load()
        if sessions.contains(where: { $0.id == session.id }) {
            try save(sessions)
            return
        }
        sessions.append(session)
        try save(sessions)
    }

    private func loadBackup() throws -> [FocusSession]? {
        guard FileManager.default.fileExists(atPath: backupURL.path) else { return nil }
        return try decoder.decode(
            [FocusSession].self,
            from: Data(contentsOf: backupURL)
        )
    }
}

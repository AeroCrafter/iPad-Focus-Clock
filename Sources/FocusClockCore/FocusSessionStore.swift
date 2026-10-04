import Foundation

public final class FocusSessionStore: @unchecked Sendable {
    private let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL) {
        self.fileURL = fileURL
        encoder = JSONEncoder()
        decoder = JSONDecoder()
    }

    public func load() throws -> [FocusSession] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        return try decoder.decode([FocusSession].self, from: data)
    }

    public func save(_ sessions: [FocusSession]) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        let data = try encoder.encode(sessions)
        try data.write(to: fileURL, options: .atomic)
    }

    public func append(_ session: FocusSession) throws {
        var sessions = try load()
        sessions.append(session)
        try save(sessions)
    }
}

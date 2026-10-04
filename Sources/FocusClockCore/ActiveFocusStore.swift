import Foundation

public struct ActiveFocusSnapshot: Codable, Equatable, Sendable {
    public let startedAt: Date
    public let plannedDuration: TimeInterval
    public let mode: FocusMode
    public let background: FocusBackground
    public let quote: String?

    public init(
        startedAt: Date,
        plannedDuration: TimeInterval,
        mode: FocusMode,
        background: FocusBackground,
        quote: String?
    ) {
        self.startedAt = startedAt
        self.plannedDuration = plannedDuration
        self.mode = mode
        self.background = background
        self.quote = quote
    }
}

public final class ActiveFocusStore: @unchecked Sendable {
    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public func load() throws -> ActiveFocusSnapshot? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        return try decoder.decode(ActiveFocusSnapshot.self, from: Data(contentsOf: fileURL))
    }

    public func save(_ snapshot: ActiveFocusSnapshot) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try encoder.encode(snapshot).write(to: fileURL, options: .atomic)
    }

    public func clear() throws {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        try FileManager.default.removeItem(at: fileURL)
    }
}

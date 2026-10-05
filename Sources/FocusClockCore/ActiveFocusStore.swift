import Foundation

public struct ActiveFocusSnapshot: Codable, Equatable, Sendable {
    public let id: UUID
    public let startedAt: Date
    public let plannedDuration: TimeInterval
    public let mode: FocusMode
    public let background: FocusBackground
    public let quote: String?
    public let customLivePhotoAssetIdentifier: String?
    public let userChoseInAppOnly: Bool

    public init(
        id: UUID = UUID(),
        startedAt: Date,
        plannedDuration: TimeInterval,
        mode: FocusMode,
        background: FocusBackground,
        quote: String?,
        customLivePhotoAssetIdentifier: String? = nil,
        userChoseInAppOnly: Bool = false
    ) {
        self.id = id
        self.startedAt = startedAt
        self.plannedDuration = plannedDuration
        self.mode = mode
        self.background = background
        self.quote = quote
        self.customLivePhotoAssetIdentifier = customLivePhotoAssetIdentifier
        self.userChoseInAppOnly = userChoseInAppOnly
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case startedAt
        case plannedDuration
        case mode
        case background
        case quote
        case customLivePhotoAssetIdentifier
        case userChoseInAppOnly
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
            startedAt: try container.decode(Date.self, forKey: .startedAt),
            plannedDuration: try container.decode(TimeInterval.self, forKey: .plannedDuration),
            mode: try container.decode(FocusMode.self, forKey: .mode),
            background: try container.decode(FocusBackground.self, forKey: .background),
            quote: try container.decodeIfPresent(String.self, forKey: .quote),
            customLivePhotoAssetIdentifier: try container.decodeIfPresent(String.self, forKey: .customLivePhotoAssetIdentifier),
            userChoseInAppOnly: try container.decodeIfPresent(Bool.self, forKey: .userChoseInAppOnly) ?? false
        )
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

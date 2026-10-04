import Foundation

public enum FocusDurationPolicy {
    public static let minimum = 5
    public static let maximum = 180
    public static let step = 5

    public static let options = Array(stride(from: minimum, through: maximum, by: step))

    public static func normalized(_ value: Int) -> Int {
        let clamped = min(max(value, minimum), maximum)
        let offset = Double(clamped - minimum) / Double(step)
        return minimum + Int(offset.rounded()) * step
    }
}

public enum FocusBackground: String, CaseIterable, Codable, Sendable, Identifiable {
    case coast
    case forest
    case sunrise
    case charcoal

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .coast: "Coast"
        case .forest: "Forest"
        case .sunrise: "Sunrise"
        case .charcoal: "Charcoal"
        }
    }

    public var isLive: Bool { self == .coast }
}

public struct FocusSettings: Codable, Equatable, Sendable {
    public var language: AppLanguage
    public var defaultDurationMinutes: Int
    public var defaultMode: FocusMode
    public var background: FocusBackground
    public var keepScreenAwake: Bool
    public var aiSuggestions: Bool
    public var motionEnabled: Bool
    public var customQuote: String?
    public var customLivePhotoAssetIdentifier: String?

    public init(
        language: AppLanguage = .english,
        defaultDurationMinutes: Int = 50,
        defaultMode: FocusMode = .fullLock,
        background: FocusBackground = .coast,
        keepScreenAwake: Bool = true,
        aiSuggestions: Bool = true,
        motionEnabled: Bool = true,
        customQuote: String? = nil,
        customLivePhotoAssetIdentifier: String? = nil
    ) {
        self.language = language
        self.defaultDurationMinutes = FocusDurationPolicy.normalized(defaultDurationMinutes)
        self.defaultMode = defaultMode
        self.background = background
        self.keepScreenAwake = keepScreenAwake
        self.aiSuggestions = aiSuggestions
        self.motionEnabled = motionEnabled
        self.customQuote = customQuote
        self.customLivePhotoAssetIdentifier = customLivePhotoAssetIdentifier
    }
}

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

public struct FocusSettingsResetPlan: Equatable, Sendable {
    public let settings: FocusSettings
    public let removesCustomAssets: Bool

    public init() {
        settings = FocusSettings()
        removesCustomAssets = true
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

public enum FocusBackgroundPolicy {
    public static func usesCustomBackground(
        imageDataAvailable: Bool,
        livePhotoAssetIdentifier: String?
    ) -> Bool {
        imageDataAvailable || livePhotoAssetIdentifier?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty == false
    }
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
    public var customQuoteSource: String?
    public var customQuoteIsVerified: Bool

    public init(
        language: AppLanguage = .english,
        defaultDurationMinutes: Int = 50,
        defaultMode: FocusMode = .fullLock,
        background: FocusBackground = .coast,
        keepScreenAwake: Bool = true,
        aiSuggestions: Bool = true,
        motionEnabled: Bool = true,
        customQuote: String? = nil,
        customLivePhotoAssetIdentifier: String? = nil,
        customQuoteSource: String? = nil,
        customQuoteIsVerified: Bool = false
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
        self.customQuoteSource = customQuoteSource
        self.customQuoteIsVerified = customQuoteIsVerified
    }

    private enum CodingKeys: String, CodingKey {
        case language
        case defaultDurationMinutes
        case defaultMode
        case background
        case keepScreenAwake
        case aiSuggestions
        case motionEnabled
        case customQuote
        case customLivePhotoAssetIdentifier
        case customQuoteSource
        case customQuoteIsVerified
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = FocusSettings()
        self.init(
            language: try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? defaults.language,
            defaultDurationMinutes: try container.decodeIfPresent(Int.self, forKey: .defaultDurationMinutes) ?? defaults.defaultDurationMinutes,
            defaultMode: try container.decodeIfPresent(FocusMode.self, forKey: .defaultMode) ?? defaults.defaultMode,
            background: try container.decodeIfPresent(FocusBackground.self, forKey: .background) ?? defaults.background,
            keepScreenAwake: try container.decodeIfPresent(Bool.self, forKey: .keepScreenAwake) ?? defaults.keepScreenAwake,
            aiSuggestions: try container.decodeIfPresent(Bool.self, forKey: .aiSuggestions) ?? defaults.aiSuggestions,
            motionEnabled: try container.decodeIfPresent(Bool.self, forKey: .motionEnabled) ?? defaults.motionEnabled,
            customQuote: try container.decodeIfPresent(String.self, forKey: .customQuote),
            customLivePhotoAssetIdentifier: try container.decodeIfPresent(String.self, forKey: .customLivePhotoAssetIdentifier),
            customQuoteSource: try container.decodeIfPresent(String.self, forKey: .customQuoteSource),
            customQuoteIsVerified: try container.decodeIfPresent(Bool.self, forKey: .customQuoteIsVerified) ?? defaults.customQuoteIsVerified
        )
    }
}

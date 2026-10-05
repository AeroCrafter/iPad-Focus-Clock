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

public enum FocusDurationSecondsPolicy {
    public static let minimum = 1
    public static let maximum = 23 * 3_600 + 59 * 60 + 59

    public static func normalized(_ value: Int) -> Int {
        min(max(value, minimum), maximum)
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
        livePhotoAvailable: Bool
    ) -> Bool {
        imageDataAvailable || livePhotoAvailable
    }
}

public enum LivePhotoPersistencePolicy {
    public static func canSave(
        assetIdentifier: String?,
        libraryReadAccessGranted: Bool
    ) -> Bool {
        guard libraryReadAccessGranted,
              let assetIdentifier,
              assetIdentifier.isEmpty == false else { return false }
        return true
    }
}

public enum LivePhotoPlaybackAction: Equatable, Sendable {
    case start
    case stop
    case none
}

public enum LivePhotoPlaybackPolicy {
    public static func action(
        livePhotoChanged: Bool,
        motionEnabled: Bool,
        wasMotionEnabled: Bool
    ) -> LivePhotoPlaybackAction {
        if motionEnabled == false {
            return wasMotionEnabled ? .stop : .none
        }
        return livePhotoChanged || wasMotionEnabled == false ? .start : .none
    }
}

public struct FocusSettings: Codable, Equatable, Sendable {
    public var language: AppLanguage
    public var defaultDurationSeconds: Int
    public var defaultDurationMinutes: Int {
        get { defaultDurationSeconds / 60 }
        set {
            defaultDurationSeconds = FocusDurationPolicy.normalized(newValue) * 60
        }
    }
    public var defaultMode: FocusMode
    public var background: FocusBackground
    public var keepScreenAwake: Bool
    public var completionSoundEnabled: Bool
    public var aiSuggestions: Bool
    public var motionEnabled: Bool
    public var customQuote: String?
    public var customLivePhotoAssetIdentifier: String?
    public var customQuoteSource: String?
    public var customQuoteIsVerified: Bool

    public init(
        language: AppLanguage = .english,
        defaultDurationMinutes: Int = 50,
        defaultDurationSeconds: Int? = nil,
        defaultMode: FocusMode = .fullLock,
        background: FocusBackground = .coast,
        keepScreenAwake: Bool = true,
        completionSoundEnabled: Bool = true,
        aiSuggestions: Bool = true,
        motionEnabled: Bool = true,
        customQuote: String? = nil,
        customLivePhotoAssetIdentifier: String? = nil,
        customQuoteSource: String? = nil,
        customQuoteIsVerified: Bool = false
    ) {
        self.language = language
        self.defaultDurationSeconds = FocusDurationSecondsPolicy.normalized(
            defaultDurationSeconds ?? FocusDurationPolicy.normalized(defaultDurationMinutes) * 60
        )
        self.defaultMode = defaultMode
        self.background = background
        self.keepScreenAwake = keepScreenAwake
        self.completionSoundEnabled = completionSoundEnabled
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
        case defaultDurationSeconds
        case defaultMode
        case background
        case keepScreenAwake
        case completionSoundEnabled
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
        let legacyMinutes = try container.decodeIfPresent(Int.self, forKey: .defaultDurationMinutes)
            ?? defaults.defaultDurationMinutes
        self.init(
            language: try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? defaults.language,
            defaultDurationMinutes: legacyMinutes,
            defaultDurationSeconds: try container.decodeIfPresent(Int.self, forKey: .defaultDurationSeconds),
            defaultMode: try container.decodeIfPresent(FocusMode.self, forKey: .defaultMode) ?? defaults.defaultMode,
            background: try container.decodeIfPresent(FocusBackground.self, forKey: .background) ?? defaults.background,
            keepScreenAwake: try container.decodeIfPresent(Bool.self, forKey: .keepScreenAwake) ?? defaults.keepScreenAwake,
            completionSoundEnabled: try container.decodeIfPresent(Bool.self, forKey: .completionSoundEnabled) ?? defaults.completionSoundEnabled,
            aiSuggestions: try container.decodeIfPresent(Bool.self, forKey: .aiSuggestions) ?? defaults.aiSuggestions,
            motionEnabled: try container.decodeIfPresent(Bool.self, forKey: .motionEnabled) ?? defaults.motionEnabled,
            customQuote: try container.decodeIfPresent(String.self, forKey: .customQuote),
            customLivePhotoAssetIdentifier: try container.decodeIfPresent(String.self, forKey: .customLivePhotoAssetIdentifier),
            customQuoteSource: try container.decodeIfPresent(String.self, forKey: .customQuoteSource),
            customQuoteIsVerified: try container.decodeIfPresent(Bool.self, forKey: .customQuoteIsVerified) ?? defaults.customQuoteIsVerified
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(language, forKey: .language)
        try container.encode(defaultDurationMinutes, forKey: .defaultDurationMinutes)
        try container.encode(defaultDurationSeconds, forKey: .defaultDurationSeconds)
        try container.encode(defaultMode, forKey: .defaultMode)
        try container.encode(background, forKey: .background)
        try container.encode(keepScreenAwake, forKey: .keepScreenAwake)
        try container.encode(completionSoundEnabled, forKey: .completionSoundEnabled)
        try container.encode(aiSuggestions, forKey: .aiSuggestions)
        try container.encode(motionEnabled, forKey: .motionEnabled)
        try container.encodeIfPresent(customQuote, forKey: .customQuote)
        try container.encodeIfPresent(customLivePhotoAssetIdentifier, forKey: .customLivePhotoAssetIdentifier)
        try container.encodeIfPresent(customQuoteSource, forKey: .customQuoteSource)
        try container.encode(customQuoteIsVerified, forKey: .customQuoteIsVerified)
    }
}

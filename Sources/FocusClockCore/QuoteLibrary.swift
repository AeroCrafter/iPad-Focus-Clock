import Foundation

public enum AppLanguage: String, CaseIterable, Codable, Sendable, Identifiable {
    case english
    case chinese

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .english: "English"
        case .chinese: "中文"
        }
    }
}

public struct QuoteCandidate: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let text: String
    public let source: String?
    public let language: AppLanguage
    public let isVerified: Bool
    public let isSafe: Bool

    public init(
        id: UUID = UUID(),
        text: String,
        source: String?,
        language: AppLanguage,
        isVerified: Bool,
        isSafe: Bool
    ) {
        self.id = id
        self.text = text
        self.source = source
        self.language = language
        self.isVerified = isVerified
        self.isSafe = isSafe
    }
}

public struct QuoteSearchResponse: Codable, Equatable, Sendable {
    public let quotes: [QuoteCandidate]

    public init(quotes: [QuoteCandidate]) {
        self.quotes = quotes
    }

    public func approved(for language: AppLanguage) -> [QuoteCandidate] {
        QuoteLibrary.filtered(quotes, language: language)
    }
}

public enum QuoteSearchPolicy {
    public static let maximumQueryLength = 80

    public static func normalized(_ query: String) -> String {
        String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maximumQueryLength))
    }

    public static func shouldSearch(_ query: String) -> Bool {
        normalized(query).isEmpty == false
    }
}

public enum QuoteSearchEndpointPolicy {
    public static func allows(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && url.host?.isEmpty == false
    }
}

public enum QuoteLibrary {
    public static let candidates: [QuoteCandidate] = [
        QuoteCandidate(
            text: "The quiet mind sees the next step.",
            source: "Focus Clock editorial",
            language: .english,
            isVerified: true,
            isSafe: true
        ),
        QuoteCandidate(
            text: "Small steps make a calmer you.",
            source: "Focus Clock editorial",
            language: .english,
            isVerified: true,
            isSafe: true
        ),
        QuoteCandidate(
            text: "让每一步都回到当下。",
            source: "Focus Clock editorial",
            language: .chinese,
            isVerified: true,
            isSafe: true
        ),
        QuoteCandidate(
            text: "An unverified quote that must never ship.",
            source: "Unknown",
            language: .english,
            isVerified: false,
            isSafe: true
        )
    ]

    public static func filtered(
        _ candidates: [QuoteCandidate],
        language: AppLanguage,
        maximumLength: Int = 120
    ) -> [QuoteCandidate] {
        candidates.filter {
            $0.language == language &&
            matchesLanguage($0.text, language: language) &&
            $0.isVerified &&
            $0.isSafe &&
            hasUsableSource($0.source) &&
            acceptsCustom($0.text, maximumLength: maximumLength)
        }
    }

    public static func suggestion(for language: AppLanguage) -> QuoteCandidate? {
        filtered(candidates, language: language).first
    }

    public static func search(
        _ query: String,
        language: AppLanguage
    ) -> [QuoteCandidate] {
        let approved = filtered(candidates, language: language)
        let needle = QuoteSearchPolicy.normalized(query)
        guard needle.isEmpty == false else { return approved }

        return approved.filter { candidate in
            candidate.text.localizedCaseInsensitiveContains(needle) ||
                candidate.source?.localizedCaseInsensitiveContains(needle) == true
        }
    }

    public static func approvedCandidate(
        matching text: String,
        among candidates: [QuoteCandidate],
        language: AppLanguage
    ) -> QuoteCandidate? {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return filtered(candidates, language: language).first { $0.text == normalized }
    }

    public static func acceptsCustom(_ text: String, maximumLength: Int = 120) -> Bool {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowercased = normalized.lowercased()
        let containsUnsafeWhitespace = normalized.unicodeScalars.contains {
            CharacterSet.newlines.contains($0) || CharacterSet.controlCharacters.contains($0)
        }
        return !normalized.isEmpty &&
            normalized.count <= maximumLength &&
            !containsUnsafeWhitespace &&
            !lowercased.contains("http://") &&
            !lowercased.contains("https://") &&
            !lowercased.contains("www.") &&
            !lowercased.contains("://")
    }

    public static func matchesLanguage(_ text: String, language: AppLanguage) -> Bool {
        let scalars = text.unicodeScalars
        let hasHan = scalars.contains { scalar in
            switch scalar.value {
            case 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF,
                 0x20000...0x2FA1F:
                true
            default:
                false
            }
        }

        switch language {
        case .chinese:
            return hasHan
        case .english:
            return hasHan == false && scalars.contains {
                (0x41...0x5A).contains($0.value) || (0x61...0x7A).contains($0.value)
            }
        }
    }

    private static func hasUsableSource(_ source: String?) -> Bool {
        guard let source else { return false }
        let normalized = source.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard normalized.isEmpty == false, normalized.count <= 120 else { return false }

        let placeholders = ["unknown", "unknown source", "unverified", "n/a", "na", "none", "anonymous"]
        return placeholders.contains(normalized) == false &&
            normalized.hasPrefix("unknown ") == false &&
            normalized.hasPrefix("source unavailable") == false
    }
}

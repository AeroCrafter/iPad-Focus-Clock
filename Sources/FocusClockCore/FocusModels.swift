import Foundation

public enum FocusMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case fullLock
    case quietMode

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .fullLock: "Full Lock"
        case .quietMode: "Quiet Mode"
        }
    }
}

public enum FocusSessionStatus: String, Codable, Sendable {
    case completed
    case interrupted
}

public enum HistoryRange: String, CaseIterable, Identifiable, Sendable {
    case today
    case yesterday
    case week
    case month
    case year
    case older
    case all

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .today: "Today"
        case .yesterday: "Yesterday"
        case .week: "7 days"
        case .month: "1 month"
        case .year: "1 year"
        case .older: "Older"
        case .all: "All"
        }
    }
}

public struct FocusSession: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let startedAt: Date
    public let endedAt: Date
    public let plannedDuration: TimeInterval
    public let elapsedDuration: TimeInterval
    public let mode: FocusMode
    public let status: FocusSessionStatus
    public let quote: String?

    public init(
        id: UUID = UUID(),
        startedAt: Date,
        endedAt: Date,
        plannedDuration: TimeInterval,
        elapsedDuration: TimeInterval,
        mode: FocusMode,
        status: FocusSessionStatus,
        quote: String?
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.plannedDuration = max(0, plannedDuration)
        self.elapsedDuration = max(0, elapsedDuration)
        self.mode = mode
        self.status = status
        self.quote = quote
    }
}

public struct FocusStats: Equatable, Sendable {
    public let completedCount: Int
    public let interruptedCount: Int
    public let focusedSeconds: Int

    public init(completedCount: Int, interruptedCount: Int, focusedSeconds: Int) {
        self.completedCount = completedCount
        self.interruptedCount = interruptedCount
        self.focusedSeconds = focusedSeconds
    }

    public var totalCount: Int { completedCount + interruptedCount }
}

public struct FocusModeStats: Equatable, Sendable {
    public let mode: FocusMode
    public let completedCount: Int
    public let interruptedCount: Int
    public let focusedSeconds: Int

    public init(
        mode: FocusMode,
        completedCount: Int,
        interruptedCount: Int,
        focusedSeconds: Int
    ) {
        self.mode = mode
        self.completedCount = completedCount
        self.interruptedCount = interruptedCount
        self.focusedSeconds = focusedSeconds
    }

    public var sessionCount: Int { completedCount + interruptedCount }

    public var completionRate: Double {
        guard sessionCount > 0 else { return 0 }
        return Double(completedCount) / Double(sessionCount)
    }
}

public struct FocusAnalytics: Sendable {
    public let sessions: [FocusSession]

    public init(sessions: [FocusSession]) {
        self.sessions = sessions
    }

    public func summary(
        for range: HistoryRange,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> FocusStats {
        let filtered = sessions(for: range, now: now, calendar: calendar)
        return FocusStats(
            completedCount: filtered.filter { $0.status == .completed }.count,
            interruptedCount: filtered.filter { $0.status == .interrupted }.count,
            focusedSeconds: filtered.reduce(into: 0) { total, session in
                total += Int(session.elapsedDuration.rounded())
            }
        )
    }

    public func modeSummary(
        for range: HistoryRange,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [FocusModeStats] {
        let filtered = sessions(for: range, now: now, calendar: calendar)
        return FocusMode.allCases.map { mode in
            let modeSessions = filtered.filter { $0.mode == mode }
            return FocusModeStats(
                mode: mode,
                completedCount: modeSessions.filter { $0.status == .completed }.count,
                interruptedCount: modeSessions.filter { $0.status == .interrupted }.count,
                focusedSeconds: modeSessions.reduce(into: 0) { total, session in
                    total += Int(session.elapsedDuration.rounded())
                }
            )
        }
    }

    public func sessions(
        for range: HistoryRange,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [FocusSession] {
        sessions
            .filter { range.includes($0.startedAt, now: now, calendar: calendar) }
            .sorted { $0.startedAt > $1.startedAt }
    }
}

private extension HistoryRange {
    func includes(_ date: Date, now: Date, calendar: Calendar) -> Bool {
        guard self != .all else { return true }

        let today = calendar.startOfDay(for: now)
        let start: Date
        let end: Date

        switch self {
        case .today:
            start = today
            end = calendar.date(byAdding: .day, value: 1, to: today) ?? now
        case .yesterday:
            start = calendar.date(byAdding: .day, value: -1, to: today) ?? today
            end = today
        case .week:
            start = calendar.date(byAdding: .day, value: -6, to: today) ?? today
            end = calendar.date(byAdding: .day, value: 1, to: today) ?? now
        case .month:
            start = calendar.date(byAdding: .month, value: -1, to: today) ?? today
            end = calendar.date(byAdding: .day, value: 1, to: today) ?? now
        case .year:
            start = calendar.date(byAdding: .year, value: -1, to: today) ?? today
            end = calendar.date(byAdding: .day, value: 1, to: today) ?? now
        case .older, .all:
            return date < (calendar.date(byAdding: .year, value: -1, to: today) ?? today)
        }

        return date >= start && date < end
    }
}

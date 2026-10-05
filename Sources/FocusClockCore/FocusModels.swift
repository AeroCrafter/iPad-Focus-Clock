import Foundation

public enum DashboardPresentation: Sendable {
    case compact
    case regular
}

public enum DashboardLayoutPolicy {
    public static func presentation(forWidth width: Double) -> DashboardPresentation {
        width < 1_100 ? .compact : .regular
    }
}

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

public enum FocusInterruptionReason: String, Codable, Sendable {
    case leftApp
    case endedEarly
    case restrictedAppAttempt
    case protectionInterrupted
}

public enum FocusInterruptionPolicy {
    public static func reasonWhenEnteringBackground(
        isFocusing: Bool
    ) -> FocusInterruptionReason? {
        isFocusing ? .leftApp : nil
    }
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
    public let interruptionReason: FocusInterruptionReason?
    public let quote: String?

    public init(
        id: UUID = UUID(),
        startedAt: Date,
        endedAt: Date,
        plannedDuration: TimeInterval,
        elapsedDuration: TimeInterval,
        mode: FocusMode,
        status: FocusSessionStatus,
        interruptionReason: FocusInterruptionReason? = nil,
        quote: String?
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.plannedDuration = max(0, plannedDuration)
        self.elapsedDuration = max(0, elapsedDuration)
        self.mode = mode
        self.status = status
        self.interruptionReason = interruptionReason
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

    public var completionRate: Double {
        guard totalCount > 0 else { return 0 }
        return Double(completedCount) / Double(totalCount)
    }
}

public struct FocusInterruptionStats: Equatable, Sendable {
    public let leftAppCount: Int
    public let endedEarlyCount: Int
    public let restrictedAppAttemptCount: Int
    public let protectionInterruptedCount: Int
    public let unclassifiedCount: Int

    public init(
        leftAppCount: Int,
        endedEarlyCount: Int,
        restrictedAppAttemptCount: Int,
        protectionInterruptedCount: Int = 0,
        unclassifiedCount: Int = 0
    ) {
        self.leftAppCount = leftAppCount
        self.endedEarlyCount = endedEarlyCount
        self.restrictedAppAttemptCount = restrictedAppAttemptCount
        self.protectionInterruptedCount = protectionInterruptedCount
        self.unclassifiedCount = unclassifiedCount
    }
}

public struct FocusComparison: Equatable, Sendable {
    public let current: FocusStats
    public let previous: FocusStats

    public init(current: FocusStats, previous: FocusStats) {
        self.current = current
        self.previous = previous
    }

    public var focusedSecondsDelta: Int {
        current.focusedSeconds - previous.focusedSeconds
    }

    public var completedCountDelta: Int {
        current.completedCount - previous.completedCount
    }

    public var interruptedCountDelta: Int {
        current.interruptedCount - previous.interruptedCount
    }

    public var completionRateDelta: Double {
        current.completionRate - previous.completionRate
    }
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

public struct FocusTimeBucket: Equatable, Sendable {
    public let start: Date
    public let end: Date
    public let focusedSeconds: Int

    public init(start: Date, end: Date, focusedSeconds: Int) {
        self.start = start
        self.end = end
        self.focusedSeconds = focusedSeconds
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
        stats(for: sessions(for: range, now: now, calendar: calendar))
    }

    public func interruptionSummary(
        for range: HistoryRange,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> FocusInterruptionStats {
        let filtered = sessions(for: range, now: now, calendar: calendar)
        return FocusInterruptionStats(
            leftAppCount: filtered.count { $0.interruptionReason == .leftApp },
            endedEarlyCount: filtered.count { $0.interruptionReason == .endedEarly },
            restrictedAppAttemptCount: filtered.count {
                $0.interruptionReason == .restrictedAppAttempt
            },
            protectionInterruptedCount: filtered.count {
                $0.interruptionReason == .protectionInterrupted
            },
            unclassifiedCount: filtered.count {
                $0.status == .interrupted && $0.interruptionReason == nil
            }
        )
    }

    public func comparison(
        for range: HistoryRange,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> FocusComparison {
        let current: FocusStats
        if let window = comparisonWindow(for: range, offset: 0, now: now, calendar: calendar) {
            current = stats(for: sessions(in: window))
        } else {
            current = summary(for: range, now: now, calendar: calendar)
        }

        let previous = comparisonWindow(for: range, offset: 1, now: now, calendar: calendar)
            .map { stats(for: sessions(in: $0)) }
            ?? FocusStats(completedCount: 0, interruptedCount: 0, focusedSeconds: 0)

        return FocusComparison(current: current, previous: previous)
    }

    private func stats(for filtered: [FocusSession]) -> FocusStats {
        FocusStats(
            completedCount: filtered.filter { $0.status == .completed }.count,
            interruptedCount: filtered.filter { $0.status == .interrupted }.count,
            focusedSeconds: filtered.reduce(into: 0) { total, session in
                total += Int(session.elapsedDuration.rounded())
            }
        )
    }

    private func sessions(in window: DateWindow) -> [FocusSession] {
        sessions
            .filter { $0.startedAt >= window.start && $0.startedAt < window.end }
            .sorted { $0.startedAt > $1.startedAt }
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

    public func focusTimeBuckets(
        for range: HistoryRange,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [FocusTimeBucket] {
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? now

        switch range {
        case .today:
            return [bucket(start: today, end: tomorrow)]
        case .yesterday:
            let start = calendar.date(byAdding: .day, value: -1, to: today) ?? today
            return [bucket(start: start, end: today)]
        case .week:
            return (0..<7).map { index in
                let start = calendar.date(byAdding: .day, value: index - 6, to: today) ?? today
                let end = calendar.date(byAdding: .day, value: 1, to: start) ?? tomorrow
                return bucket(start: start, end: end)
            }
        case .month:
            let start = calendar.date(byAdding: .month, value: -1, to: today) ?? today
            return splitBuckets(start: start, end: tomorrow, count: 4)
        case .year:
            let start = calendar.date(byAdding: .year, value: -1, to: today) ?? today
            return splitBuckets(start: start, end: tomorrow, count: 12)
        case .older, .all:
            let matching = sessions(for: range, now: now, calendar: calendar)
            guard let start = matching.map(\.startedAt).min(),
                  let lastEnd = matching.map(\.endedAt).max() else {
                return []
            }
            return [bucket(start: start, end: max(start.addingTimeInterval(1), lastEnd))]
        }
    }

    private func splitBuckets(start: Date, end: Date, count: Int) -> [FocusTimeBucket] {
        guard count > 0, end > start else { return [] }
        let interval = end.timeIntervalSince(start)
        return (0..<count).map { index in
            let bucketStart = start.addingTimeInterval(interval * Double(index) / Double(count))
            let bucketEnd = start.addingTimeInterval(interval * Double(index + 1) / Double(count))
            return bucket(start: bucketStart, end: bucketEnd)
        }
    }

    private func bucket(start: Date, end: Date) -> FocusTimeBucket {
        let seconds = sessions
            .filter { $0.startedAt >= start && $0.startedAt < end }
            .reduce(into: 0) { total, session in
                total += Int(session.elapsedDuration.rounded())
            }
        return FocusTimeBucket(start: start, end: end, focusedSeconds: seconds)
    }

    private struct DateWindow {
        let start: Date
        let end: Date
    }

    private func comparisonWindow(
        for range: HistoryRange,
        offset: Int,
        now: Date,
        calendar: Calendar
    ) -> DateWindow? {
        guard offset >= 0 else { return nil }
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? now

        switch range {
        case .today, .yesterday:
            let baseOffset = range == .today ? 0 : -1
            let start = calendar.date(byAdding: .day, value: baseOffset - offset, to: today) ?? today
            let end = calendar.date(byAdding: .day, value: 1, to: start) ?? tomorrow
            return DateWindow(start: start, end: end)
        case .week:
            let start = calendar.date(byAdding: .day, value: -6 - (offset * 7), to: today) ?? today
            let end = calendar.date(byAdding: .day, value: 1 - (offset * 7), to: today) ?? tomorrow
            return DateWindow(start: start, end: end)
        case .month:
            let start = calendar.date(byAdding: .month, value: -1 - offset, to: today) ?? today
            let end = offset == 0
                ? tomorrow
                : (calendar.date(byAdding: .month, value: -offset, to: today) ?? tomorrow)
            return DateWindow(start: start, end: end)
        case .year:
            let start = calendar.date(byAdding: .year, value: -1 - offset, to: today) ?? today
            let end = offset == 0
                ? tomorrow
                : (calendar.date(byAdding: .year, value: -offset, to: today) ?? tomorrow)
            return DateWindow(start: start, end: end)
        case .older, .all:
            return nil
        }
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

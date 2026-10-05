import Foundation

public struct FocusSessionLifecycle: Sendable {
    private struct ActiveFocus: Sendable {
        let startedAt: Date
        let plannedDuration: TimeInterval
        let mode: FocusMode
        let quote: String?
    }

    private var activeFocus: ActiveFocus?

    public init() {}

    public var isActive: Bool { activeFocus != nil }

    @discardableResult
    public mutating func start(
        at startedAt: Date,
        plannedDuration: TimeInterval,
        mode: FocusMode,
        quote: String?
    ) -> Bool {
        guard activeFocus == nil, plannedDuration > 0 else { return false }
        activeFocus = ActiveFocus(
            startedAt: startedAt,
            plannedDuration: plannedDuration,
            mode: mode,
            quote: quote
        )
        return true
    }

    public mutating func finish(
        at endedAt: Date,
        status: FocusSessionStatus,
        interruptionReason: FocusInterruptionReason? = nil
    ) -> FocusSession? {
        guard let activeFocus else { return nil }

        if status == .completed {
            let plannedEnd = activeFocus.startedAt.addingTimeInterval(activeFocus.plannedDuration)
            guard endedAt >= plannedEnd else { return nil }
        }

        self.activeFocus = nil

        let elapsedDuration: TimeInterval
        switch status {
        case .completed:
            elapsedDuration = activeFocus.plannedDuration
        case .interrupted:
            elapsedDuration = min(
                activeFocus.plannedDuration,
                max(0, endedAt.timeIntervalSince(activeFocus.startedAt))
            )
        }

        return FocusSession(
            startedAt: activeFocus.startedAt,
            endedAt: endedAt,
            plannedDuration: activeFocus.plannedDuration,
            elapsedDuration: elapsedDuration,
            mode: activeFocus.mode,
            status: status,
            interruptionReason: status == .interrupted ? interruptionReason : nil,
            quote: activeFocus.quote
        )
    }
}

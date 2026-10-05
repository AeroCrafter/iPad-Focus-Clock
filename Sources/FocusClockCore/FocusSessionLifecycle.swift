import Foundation

public struct FocusSessionLifecycle: Sendable {
    private struct ActiveFocus: Sendable {
        let id: UUID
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
        id: UUID = UUID(),
        at startedAt: Date,
        plannedDuration: TimeInterval,
        mode: FocusMode,
        quote: String?
    ) -> Bool {
        guard activeFocus == nil, plannedDuration > 0 else { return false }
        activeFocus = ActiveFocus(
            id: id,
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
        let plannedEnd = activeFocus.startedAt.addingTimeInterval(activeFocus.plannedDuration)

        if status == .completed {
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
            id: activeFocus.id,
            startedAt: activeFocus.startedAt,
            endedAt: status == .completed ? plannedEnd : endedAt,
            plannedDuration: activeFocus.plannedDuration,
            elapsedDuration: elapsedDuration,
            mode: activeFocus.mode,
            status: status,
            interruptionReason: status == .interrupted ? interruptionReason : nil,
            quote: activeFocus.quote
        )
    }
}

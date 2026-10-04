import Foundation

public struct FocusTimerEngine: Equatable, Sendable {
    public let durationSeconds: Int
    public private(set) var remainingSeconds: Int
    public private(set) var isRunning = false

    public init(duration: TimeInterval) {
        let seconds = max(0, Int(duration.rounded()))
        durationSeconds = seconds
        remainingSeconds = seconds
    }

    public mutating func start() {
        guard durationSeconds > 0, remainingSeconds > 0 else { return }
        isRunning = true
    }

    @discardableResult
    public mutating func advance(by seconds: TimeInterval) -> Bool {
        guard isRunning else { return false }
        remainingSeconds = max(0, remainingSeconds - max(0, Int(seconds.rounded(.down))))
        if remainingSeconds == 0 {
            isRunning = false
            return true
        }
        return false
    }

    public mutating func stop() {
        isRunning = false
    }
}

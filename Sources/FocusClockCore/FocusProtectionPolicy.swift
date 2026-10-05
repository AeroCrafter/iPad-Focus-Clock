import Foundation

public enum FocusProtectionState: String, Equatable, Sendable {
    case fullyProtected
    case systemFocus
    case inApp
}

public enum FocusProtectionPolicy {
    public static func shouldRequestAssessmentSession(
        for mode: FocusMode,
        currentlyActive: Bool,
        userChoseInAppOnly: Bool = false
    ) -> Bool {
        mode == .fullLock && !currentlyActive && !userChoseInAppOnly
    }

    public static func canBeginProtectedFocus(
        for mode: FocusMode,
        assessmentSessionBegan: Bool
    ) -> Bool {
        mode != .fullLock || assessmentSessionBegan
    }

    public static func state(
        for mode: FocusMode,
        assessmentSessionActive: Bool,
        systemFocusEnabled: Bool
    ) -> FocusProtectionState {
        if mode == .fullLock && assessmentSessionActive {
            return .fullyProtected
        }
        if systemFocusEnabled {
            return .systemFocus
        }
        return .inApp
    }

    public static func needsUserAction(
        for mode: FocusMode,
        state: FocusProtectionState
    ) -> Bool {
        mode == .fullLock && state != .fullyProtected
    }
}

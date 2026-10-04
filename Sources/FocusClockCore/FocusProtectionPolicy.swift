import Foundation

public enum FocusProtectionState: String, Equatable, Sendable {
    case fullyProtected
    case guidedAccess
    case systemFocus
    case inApp
}

public enum FocusProtectionPolicy {
    public static func shouldRequestGuidedAccess(
        for mode: FocusMode,
        currentlyEnabled: Bool,
        userChoseInAppOnly: Bool = false
    ) -> Bool {
        mode == .fullLock && !currentlyEnabled && !userChoseInAppOnly
    }

    public static func shouldReleaseGuidedAccess(requestedByApp: Bool) -> Bool {
        requestedByApp
    }

    public static func state(
        for mode: FocusMode,
        guidedAccessEnabled: Bool,
        systemFocusEnabled: Bool
    ) -> FocusProtectionState {
        if mode == .fullLock && guidedAccessEnabled && systemFocusEnabled {
            return .fullyProtected
        }
        if guidedAccessEnabled {
            return .guidedAccess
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

import Foundation

public enum FocusProtectionPolicy {
    public static func shouldRequestGuidedAccess(
        for mode: FocusMode,
        currentlyEnabled: Bool
    ) -> Bool {
        mode == .fullLock && !currentlyEnabled
    }

    public static func shouldReleaseGuidedAccess(requestedByApp: Bool) -> Bool {
        requestedByApp
    }
}

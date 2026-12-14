import Foundation
import IOKit.pwr_mgt

/// Keeps the Mac awake through an IOKit power assertion (the same mechanism `caffeinate` uses).
@MainActor
final class SleepBlocker {
    private var assertionID: IOPMAssertionID = 0
    private(set) var isActive = false

    /// Returns false when IOKit refuses the assertion, so the caller can say so instead of
    /// pretending the Mac is being kept awake.
    @discardableResult
    func start(allowDisplaySleep: Bool) -> Bool {
        let type = allowDisplaySleep
            ? kIOPMAssertionTypePreventUserIdleSystemSleep
            : kIOPMAssertionTypePreventUserIdleDisplaySleep
        let reason = String(localized: "PíoPío is keeping your Mac awake")
        var newID: IOPMAssertionID = 0
        let result = IOPMAssertionCreateWithName(
            type as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &newID)
        guard result == kIOReturnSuccess else {
            // Keep whatever assertion was already held: a failed switch must not leave
            // the session with none.
            return false
        }
        if isActive { IOPMAssertionRelease(assertionID) }
        assertionID = newID
        isActive = true
        return true
    }

    func stop() {
        guard isActive else { return }
        IOPMAssertionRelease(assertionID)
        isActive = false
    }
}

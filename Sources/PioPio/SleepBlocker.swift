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
        stop()
        let type = allowDisplaySleep
            ? kIOPMAssertionTypePreventUserIdleSystemSleep
            : kIOPMAssertionTypePreventUserIdleDisplaySleep
        let reason = String(localized: "PíoPío is keeping your Mac awake")
        let result = IOPMAssertionCreateWithName(
            type as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &assertionID)
        isActive = (result == kIOReturnSuccess)
        return isActive
    }

    func stop() {
        guard isActive else { return }
        IOPMAssertionRelease(assertionID)
        isActive = false
    }
}

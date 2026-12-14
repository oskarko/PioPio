import IOKit.pwr_mgt

/// Keeps the Mac awake through an IOKit power assertion (the same mechanism `caffeinate` uses).
@MainActor
final class SleepBlocker {
    private var assertionID: IOPMAssertionID = 0
    private(set) var isActive = false

    func start(allowDisplaySleep: Bool) {
        stop()
        let type = allowDisplaySleep
            ? kIOPMAssertionTypePreventUserIdleSystemSleep
            : kIOPMAssertionTypePreventUserIdleDisplaySleep
        let result = IOPMAssertionCreateWithName(
            type as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "PíoPío mantiene el Mac despierto" as CFString,
            &assertionID)
        isActive = (result == kIOReturnSuccess)
    }

    func stop() {
        guard isActive else { return }
        IOPMAssertionRelease(assertionID)
        isActive = false
    }
}

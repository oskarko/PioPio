import AppKit
import ApplicationServices
import PioPioCore

/// Runs the `IdlePolicy` once a second against the real system and posts the 1 px nudge.
@MainActor
final class CursorJiggler {
    enum State: Equatable {
        case off
        case waiting(remaining: Int)   // waiting for the user to go idle
        case active                    // user is idle; simulating activity
        case needsPermission           // Accessibility permission missing
    }

    var onStateChange: ((State) -> Void)?
    private(set) var state: State = .off
    var isRunning: Bool { timer != nil }

    private var policy = IdlePolicy(interval: 10, idleThreshold: 60)
    private var timer: Timer?

    /// Starts (or restarts) the helper. Restarting always begins a fresh idle wait.
    func start(interval: TimeInterval, idleThreshold: TimeInterval) {
        stop()
        policy.interval = interval
        policy.idleThreshold = idleThreshold
        policy.reset(now: Date(), cursor: Self.cursorPosition())
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        t.tolerance = 0.1
        RunLoop.main.add(t, forMode: .common)
        timer = t
        tick()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        setState(.off)
    }

    private func tick() {
        let cursor = Self.cursorPosition()
        let decision = policy.evaluate(
            now: Date(),
            secondsSinceLastInput: Self.secondsSinceLastInput(),
            secondsSinceLastOtherInput: Self.secondsSinceLastOtherInput(),
            cursor: cursor,
            hasPermission: AXIsProcessTrusted())
        switch decision {
        case .waiting(let remaining):
            setState(.waiting(remaining: remaining))
        case .needsPermission:
            setState(.needsPermission)
        case .active(let shouldNudge):
            setState(.active)
            if shouldNudge {
                Self.nudge(at: cursor)
                policy.recordNudge(at: Date())
            }
        }
    }

    private func setState(_ newState: State) {
        guard newState != state else { return }
        state = newState
        onStateChange?(newState)
    }

    /// System-wide time since the last keyboard, mouse or trackpad event.
    private static func secondsSinceLastInput() -> TimeInterval {
        // kCGAnyInputEventType (~0) is not imported into Swift.
        guard let anyInput = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: anyInput)
    }

    /// Time since the last input that is not mouse movement: keys, clicks, scroll, modifiers.
    /// Our own nudges only post mouse-moved events, so this is always the user.
    private static func secondsSinceLastOtherInput() -> TimeInterval {
        let types: [CGEventType] = [.keyDown, .keyUp, .flagsChanged, .leftMouseDown, .leftMouseUp,
                                    .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp,
                                    .scrollWheel]
        return types
            .map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }
            .min() ?? 0
    }

    /// Global Quartz coordinates (top-left origin), as used by CGEvent.
    private static func cursorPosition() -> CGPoint {
        CGEvent(source: nil)?.location ?? .zero
    }

    /// Moves the cursor 1 px and straight back: the system registers activity, the user sees nothing.
    private static func nudge(at p: CGPoint) {
        let source = CGEventSource(stateID: .hidSystemState)
        for point in [CGPoint(x: p.x + 1, y: p.y), p] {
            CGEvent(mouseEventSource: source, mouseType: .mouseMoved,
                    mouseCursorPosition: point, mouseButton: .left)?
                .post(tap: .cghidEventTap)
        }
    }
}

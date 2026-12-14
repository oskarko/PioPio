import AppKit
import ApplicationServices

/// Simulates mouse activity ONLY while the user is away from the keyboard and mouse.
///
/// Guarantees:
/// - Never acts before `idleThreshold` seconds of real inactivity, counted from activation
///   (a threshold of 0 starts right away, but always requires 2 s without user input).
/// - Never acts more often than `interval`: a single timer, gated on elapsed time.
/// - As soon as the user moves the mouse, types or clicks, the full threshold starts again.
/// - The cursor never jumps: it moves 1 px and returns to the same spot in the same instant.
@MainActor
final class CursorJiggler {
    enum State: Equatable {
        case off
        case waiting(remaining: Int)   // waiting for the user to go idle
        case active                    // user is idle; simulating activity
        case needsPermission           // Accessibility permission missing
    }

    var interval: TimeInterval = 10
    var idleThreshold: TimeInterval = 60
    var onStateChange: ((State) -> Void)?
    private(set) var state: State = .off

    private static let minimumQuiet: TimeInterval = 2
    private var timer: Timer?
    private var lastJiggleAt = Date.distantPast
    private var lastRealActivity = Date()
    private var lastKnownPosition: CGPoint?

    func start() {
        stop()
        // With a threshold of 0 ("Immediately") there is no initial wait; otherwise count from now.
        lastRealActivity = idleThreshold <= 0 ? .distantPast : Date()
        lastJiggleAt = .distantPast
        lastKnownPosition = Self.cursorPosition()
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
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
        let now = Date()

        // 1) Was there any input event (keyboard, mouse, click, scroll) that we did not post?
        let anyInput = CGEventType(rawValue: ~0)!
        let idle = CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: anyInput)
        let lastEventAt = now.addingTimeInterval(-idle)
        if lastEventAt > lastJiggleAt.addingTimeInterval(0.75) && lastEventAt > lastRealActivity {
            lastRealActivity = lastEventAt
        }

        // 2) Did the cursor move away from where we left it? (our nudge always returns to the original point)
        let position = Self.cursorPosition()
        if let previous = lastKnownPosition, hypot(position.x - previous.x, position.y - previous.y) > 1.5 {
            lastRealActivity = now
        }
        lastKnownPosition = position

        // Even with a threshold of 0, never act if the user did anything in the last 2 s:
        // the nudge can never fight a real mouse, and real input already keeps the Mac active.
        let threshold = max(idleThreshold, Self.minimumQuiet)
        let userIdle = now.timeIntervalSince(lastRealActivity)
        guard userIdle >= threshold else {
            setState(.waiting(remaining: Int((threshold - userIdle).rounded(.up))))
            return
        }
        guard AXIsProcessTrusted() else {
            setState(.needsPermission)
            return
        }
        setState(.active)
        if now.timeIntervalSince(lastJiggleAt) >= interval {
            Self.nudge(at: position)
            lastJiggleAt = Date()
        }
    }

    private func setState(_ newState: State) {
        guard newState != state else { return }
        state = newState
        onStateChange?(newState)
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

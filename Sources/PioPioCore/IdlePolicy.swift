import CoreGraphics
import Foundation

/// Decides when the cursor helper may act. Pure value type: the caller supplies the clock,
/// the system idle time and the cursor position, so every rule can be unit tested.
///
/// Guarantees:
/// - Never acts before `idleThreshold` seconds of real inactivity, counted from `reset`
///   (a threshold of 0 starts right away, but still requires `minimumQuiet` seconds without input).
/// - Never asks for a nudge more often than `interval`.
/// - Any real input restarts the full threshold: keyboard, clicks and scroll always count,
///   mouse movement counts once it is clearly not our own nudge, and so does the cursor
///   leaving the spot where we left it.
public struct IdlePolicy: Sendable {
    public enum Decision: Equatable, Sendable {
        /// The user is (or was recently) active; the helper may act in `remaining` seconds.
        case waiting(remaining: Int)
        /// The user is idle, but the app may not post mouse events.
        case needsPermission
        /// The user is idle. `shouldNudge` is true when the interval has elapsed.
        case active(shouldNudge: Bool)
    }

    /// Minimum quiet time, even with a threshold of 0, so a nudge can never fight a real mouse.
    public static let minimumQuiet: TimeInterval = 2
    /// Mouse-moved events up to this long after our own nudge are considered to be the nudge
    /// itself. Other input (keys, clicks, scroll) is never ours, so it needs no grace.
    public static let ownEventGrace: TimeInterval = 0.75
    /// Cursor movement (in points) above this is treated as the user moving the mouse.
    public static let movementTolerance: CGFloat = 1.5

    public var interval: TimeInterval
    public var idleThreshold: TimeInterval
    public private(set) var lastNudgeAt: Date = .distantPast
    public private(set) var lastRealActivity: Date = .distantPast
    private var lastKnownPosition: CGPoint?

    public init(interval: TimeInterval, idleThreshold: TimeInterval) {
        self.interval = interval
        self.idleThreshold = idleThreshold
    }

    /// Starts a new run. With a threshold of 0 there is no initial wait; otherwise it counts from `now`.
    public mutating func reset(now: Date, cursor: CGPoint?) {
        lastRealActivity = idleThreshold <= 0 ? .distantPast : now
        lastNudgeAt = .distantPast
        lastKnownPosition = cursor
    }

    /// Evaluates one tick.
    /// - Parameters:
    ///   - secondsSinceLastInput: system-wide time since the last input event of any kind
    ///     (this includes the events posted by our own nudges).
    ///   - secondsSinceLastOtherInput: time since the last input that is not mouse movement
    ///     (keyboard, clicks, scroll). Our nudges only post mouse-moved events, so this is
    ///     always the user. Pass nil when it cannot be told apart.
    ///   - cursor: current pointer position.
    ///   - hasPermission: whether the app may post mouse events.
    public mutating func evaluate(now: Date, secondsSinceLastInput: TimeInterval,
                                  secondsSinceLastOtherInput: TimeInterval? = nil,
                                  cursor: CGPoint, hasPermission: Bool) -> Decision {
        // 1) Any input event that we did not post counts as real activity. Mouse movement gets
        //    a short grace after our own nudge; everything else counts at once.
        let lastEventAt = now.addingTimeInterval(-max(0, secondsSinceLastInput))
        if lastEventAt > lastNudgeAt.addingTimeInterval(Self.ownEventGrace), lastEventAt > lastRealActivity {
            lastRealActivity = lastEventAt
        }
        if let other = secondsSinceLastOtherInput {
            let lastOtherAt = now.addingTimeInterval(-max(0, other))
            if lastOtherAt > lastRealActivity {
                lastRealActivity = lastOtherAt
            }
        }

        // 2) Our nudge always returns the pointer to where it was, so any other movement is the user.
        if let previous = lastKnownPosition,
           hypot(cursor.x - previous.x, cursor.y - previous.y) > Self.movementTolerance {
            lastRealActivity = now
        }
        lastKnownPosition = cursor

        let threshold = max(idleThreshold, Self.minimumQuiet)
        let userIdle = now.timeIntervalSince(lastRealActivity)
        guard userIdle >= threshold else {
            return .waiting(remaining: Int((threshold - userIdle).rounded(.up)))
        }
        guard hasPermission else { return .needsPermission }
        return .active(shouldNudge: now.timeIntervalSince(lastNudgeAt) >= interval)
    }

    /// Call right after posting a nudge.
    public mutating func recordNudge(at date: Date) {
        lastNudgeAt = date
    }
}

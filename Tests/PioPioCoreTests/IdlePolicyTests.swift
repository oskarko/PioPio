import CoreGraphics
import Foundation
import Testing
@testable import PioPioCore

/// Drives an IdlePolicy with a fake clock and a fake input source.
private struct Harness {
    var policy: IdlePolicy
    var now = Date(timeIntervalSinceReferenceDate: 1_000_000)
    var lastInputAt: Date
    var cursor = CGPoint(x: 500, y: 400)
    var hasPermission = true
    var nudges: [Date] = []

    init(interval: TimeInterval, threshold: TimeInterval) {
        policy = IdlePolicy(interval: interval, idleThreshold: threshold)
        lastInputAt = now
        policy.reset(now: now, cursor: cursor)
    }

    /// Advances the clock one second at a time, nudging when the policy says so.
    @discardableResult
    mutating func run(seconds: Int) -> IdlePolicy.Decision {
        var decision = IdlePolicy.Decision.waiting(remaining: 0)
        for _ in 0..<seconds {
            now.addTimeInterval(1)
            decision = policy.evaluate(now: now, secondsSinceLastInput: now.timeIntervalSince(lastInputAt),
                                       cursor: cursor, hasPermission: hasPermission)
            if decision == .active(shouldNudge: true) {
                // A nudge is input as far as the system is concerned.
                lastInputAt = now
                policy.recordNudge(at: now)
                nudges.append(now)
            }
        }
        return decision
    }

    mutating func userTypes() { lastInputAt = now }
    mutating func userMovesMouse() { cursor.x += 40; lastInputAt = now }
}

@Suite("Idle policy")
struct IdlePolicyTests {
    @Test("Waits for the full threshold after starting")
    func waitsForThreshold() {
        var h = Harness(interval: 10, threshold: 60)
        #expect(h.run(seconds: 59) == .waiting(remaining: 1))
        #expect(h.nudges.isEmpty)
        h.run(seconds: 1)
        #expect(h.nudges.count == 1)
    }

    @Test("Never nudges more often than the interval")
    func respectsInterval() {
        var h = Harness(interval: 10, threshold: 60)
        h.run(seconds: 60 + 95)
        #expect(h.nudges.count == 10)
        let gaps = zip(h.nudges.dropFirst(), h.nudges).map { $0.timeIntervalSince($1) }
        #expect(gaps.allSatisfy { $0 == 10 })
    }

    @Test("Our own nudges are not mistaken for the user")
    func ownNudgesDoNotResetIdle() {
        var h = Harness(interval: 10, threshold: 30)
        h.run(seconds: 30 + 60)
        #expect(h.nudges.count == 7)
    }

    @Test("Typing restarts the whole threshold")
    func typingResets() {
        var h = Harness(interval: 10, threshold: 60)
        h.run(seconds: 75)   // last nudge at 70 s, so the typing is clearly not our own event
        let before = h.nudges.count
        h.userTypes()
        #expect(h.run(seconds: 59) == .waiting(remaining: 1))
        #expect(h.nudges.count == before)
        h.run(seconds: 1)
        #expect(h.nudges.count == before + 1)
    }

    @Test("Moving the mouse stops the helper at once")
    func mouseMovementResets() {
        var h = Harness(interval: 10, threshold: 30)
        h.run(seconds: 45)
        let before = h.nudges.count
        h.userMovesMouse()
        #expect(h.run(seconds: 1) == .waiting(remaining: 30))
        h.run(seconds: 28)
        #expect(h.nudges.count == before)
    }

    @Test("Input within the grace period after a nudge is taken for the nudge itself")
    func graceWindow() {
        var h = Harness(interval: 10, threshold: 30)
        h.run(seconds: 30)
        #expect(h.nudges.count == 1)
        h.lastInputAt = h.now.addingTimeInterval(0.5)
        #expect(h.run(seconds: 1) == .active(shouldNudge: false))
    }

    @Test("Cursor movement alone counts, even without an input event")
    func cursorOnlyMovement() {
        var h = Harness(interval: 10, threshold: 30)
        h.run(seconds: 35)
        h.cursor.y += 10
        #expect(h.run(seconds: 1) == .waiting(remaining: 30))
    }

    @Test("A 1 px difference is tolerated")
    func subPixelJitterIgnored() {
        var h = Harness(interval: 10, threshold: 30)
        h.run(seconds: 35)
        h.cursor.x += 1
        #expect(h.run(seconds: 1) == .active(shouldNudge: false))
    }

    @Test("Immediately starts at once when the user is already idle")
    func immediatelyWhenIdle() {
        var h = Harness(interval: 10, threshold: 0)
        h.lastInputAt = h.now.addingTimeInterval(-30)
        h.run(seconds: 1)
        #expect(h.nudges.count == 1)
    }

    @Test("Immediately still requires two quiet seconds")
    func immediatelyKeepsMinimumQuiet() {
        var h = Harness(interval: 10, threshold: 0)
        h.userTypes()
        #expect(h.run(seconds: 1) == .waiting(remaining: 1))
        #expect(h.nudges.isEmpty)
        h.run(seconds: 1)
        #expect(h.nudges.count == 1)
    }

    @Test("Reports a missing permission instead of nudging")
    func needsPermission() {
        var h = Harness(interval: 10, threshold: 30)
        h.hasPermission = false
        #expect(h.run(seconds: 40) == .needsPermission)
        #expect(h.nudges.isEmpty)
    }

    @Test("Reset restarts the threshold and the interval")
    func resetRestarts() {
        var h = Harness(interval: 10, threshold: 30)
        h.run(seconds: 45)
        h.policy.reset(now: h.now, cursor: h.cursor)
        #expect(h.policy.lastNudgeAt == .distantPast)
        #expect(h.run(seconds: 29) == .waiting(remaining: 1))
    }
}

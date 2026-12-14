import Foundation

/// A reading of the power source. Macs without a battery produce no snapshot at all.
public struct PowerSnapshot: Equatable, Sendable {
    public var onBattery: Bool
    /// Charge in percent, if known.
    public var level: Int?

    public init(onBattery: Bool, level: Int?) {
        self.onBattery = onBattery
        self.level = level
    }
}

public enum BatteryStopReason: Equatable, Sendable {
    case onBattery
    case lowBattery(level: Int)
}

public struct BatteryRule: Equatable, Sendable {
    public var stopOnBattery: Bool
    public var stopBelowEnabled: Bool
    public var stopBelowLevel: Int

    public init(stopOnBattery: Bool = false, stopBelowEnabled: Bool = false, stopBelowLevel: Int = 20) {
        self.stopOnBattery = stopOnBattery
        self.stopBelowEnabled = stopBelowEnabled
        self.stopBelowLevel = stopBelowLevel
    }

    public var isEnabled: Bool { stopOnBattery || stopBelowEnabled }

    /// Why a session should stop with this reading, if it should. Never while on AC power.
    public func violation(_ snapshot: PowerSnapshot) -> BatteryStopReason? {
        guard snapshot.onBattery else { return nil }
        if stopOnBattery { return .onBattery }
        if stopBelowEnabled, let level = snapshot.level, level <= stopBelowLevel {
            return .lowBattery(level: level)
        }
        return nil
    }
}

/// Applies a `BatteryRule` to a running session, but only on a change for the worse:
/// a session the user starts while the rule already applies (say, on battery) keeps running until
/// the condition clears and then happens again. Changing the rule re-arms it the same way.
public struct BatteryGuard: Sendable {
    public private(set) var rule: BatteryRule
    private var armed = true

    public init(rule: BatteryRule) {
        self.rule = rule
    }

    /// Call when a session starts or the rule changes.
    public mutating func begin(rule: BatteryRule? = nil, with snapshot: PowerSnapshot?) {
        if let rule { self.rule = rule }
        armed = snapshot.map { self.rule.violation($0) == nil } ?? true
    }

    /// Call periodically during a session. Returns a reason when the session should stop.
    public mutating func check(_ snapshot: PowerSnapshot?) -> BatteryStopReason? {
        guard let snapshot else { return nil }
        guard let reason = rule.violation(snapshot) else {
            armed = true
            return nil
        }
        return armed ? reason : nil
    }
}

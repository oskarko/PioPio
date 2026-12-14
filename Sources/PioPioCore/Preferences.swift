import Foundation
import Observation

/// User preferences, persisted in UserDefaults and observable from SwiftUI.
@MainActor
@Observable
public final class Preferences {
    /// What changed, so the app only re-applies the part that is affected.
    public enum Change: Sendable {
        case displaySleep, cursor, hotKey, battery, statusItem, other
    }

    public static let intervalRange: ClosedRange<TimeInterval> = 5...3600
    public static let thresholdRange: ClosedRange<TimeInterval> = 0...3600
    public static let batteryLevelRange: ClosedRange<Int> = 5...95
    /// Matches what the custom-session view can pick: 5 min to 23 h 55 min.
    public static let customDurationRange: ClosedRange<TimeInterval> = 300...86_100

    @ObservationIgnored public var onChange: ((Change) -> Void)?
    @ObservationIgnored private let defaults: UserDefaults

    public var allowDisplaySleep: Bool {
        didSet { save(allowDisplaySleep, old: oldValue, Key.allowDisplaySleep, .displaySleep) }
    }
    public var jiggleEnabled: Bool {
        didSet { save(jiggleEnabled, old: oldValue, Key.jiggleEnabled, .cursor) }
    }
    /// Seconds between nudges, within `intervalRange`.
    public var jiggleInterval: TimeInterval {
        didSet {
            let clamped = jiggleInterval.clamped(to: Self.intervalRange)
            if clamped != jiggleInterval { jiggleInterval = clamped }
            save(clamped, old: oldValue.clamped(to: Self.intervalRange), Key.jiggleInterval, .cursor)
        }
    }
    /// Seconds of inactivity before the helper acts, within `thresholdRange`. 0 means immediately.
    public var idleThreshold: TimeInterval {
        didSet {
            let clamped = idleThreshold.clamped(to: Self.thresholdRange)
            if clamped != idleThreshold { idleThreshold = clamped }
            save(clamped, old: oldValue.clamped(to: Self.thresholdRange), Key.idleThreshold, .cursor)
        }
    }
    public var showCountdown: Bool {
        didSet { save(showCountdown, old: oldValue, Key.showCountdown, .statusItem) }
    }
    public var notifyOnEnd: Bool {
        didSet { save(notifyOnEnd, old: oldValue, Key.notifyOnEnd, .other) }
    }
    public var hotKey: HotKeyPreset {
        didSet { save(hotKey.rawValue, old: oldValue.rawValue, Key.hotKey, .hotKey) }
    }
    public var stopOnBattery: Bool {
        didSet { save(stopOnBattery, old: oldValue, Key.stopOnBattery, .battery) }
    }
    public var stopBelowEnabled: Bool {
        didSet { save(stopBelowEnabled, old: oldValue, Key.stopBelowEnabled, .battery) }
    }
    /// Battery percentage, within `batteryLevelRange`.
    public var stopBelowLevel: Int {
        didSet {
            let clamped = stopBelowLevel.clamped(to: Self.batteryLevelRange)
            if clamped != stopBelowLevel { stopBelowLevel = clamped }
            save(clamped, old: oldValue.clamped(to: Self.batteryLevelRange), Key.stopBelowLevel, .battery)
        }
    }
    public var restoreLastSession: Bool {
        didSet { save(restoreLastSession, old: oldValue, Key.restoreLastSession, .other) }
    }
    /// Length of the last custom session, used as the starting value next time.
    public var lastCustomDuration: TimeInterval {
        didSet {
            let clamped = lastCustomDuration.clamped(to: Self.customDurationRange)
            if clamped != lastCustomDuration { lastCustomDuration = clamped }
            save(clamped, old: oldValue.clamped(to: Self.customDurationRange), Key.lastCustomDuration, .other)
        }
    }
    /// The running session, kept so it can be resumed after a relaunch.
    public var savedSession: SavedSession? {
        didSet {
            if let savedSession, let data = try? JSONEncoder().encode(savedSession) {
                defaults.set(data, forKey: Key.savedSession)
            } else {
                defaults.removeObject(forKey: Key.savedSession)
            }
        }
    }

    public var batteryRule: BatteryRule {
        BatteryRule(stopOnBattery: stopOnBattery, stopBelowEnabled: stopBelowEnabled, stopBelowLevel: stopBelowLevel)
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.allowDisplaySleep: false,
            Key.jiggleEnabled: false,
            Key.jiggleInterval: 10.0,
            Key.idleThreshold: 60.0,
            Key.showCountdown: false,
            Key.notifyOnEnd: true,
            Key.hotKey: HotKeyPreset.default.rawValue,
            Key.stopOnBattery: false,
            Key.stopBelowEnabled: false,
            Key.stopBelowLevel: 20,
            Key.restoreLastSession: false,
            Key.lastCustomDuration: 5400.0,
        ])
        allowDisplaySleep = defaults.bool(forKey: Key.allowDisplaySleep)
        jiggleEnabled = defaults.bool(forKey: Key.jiggleEnabled)
        jiggleInterval = defaults.double(forKey: Key.jiggleInterval).clamped(to: Self.intervalRange)
        idleThreshold = defaults.double(forKey: Key.idleThreshold).clamped(to: Self.thresholdRange)
        showCountdown = defaults.bool(forKey: Key.showCountdown)
        notifyOnEnd = defaults.bool(forKey: Key.notifyOnEnd)
        hotKey = HotKeyPreset(rawValue: defaults.string(forKey: Key.hotKey) ?? "") ?? .default
        stopOnBattery = defaults.bool(forKey: Key.stopOnBattery)
        stopBelowEnabled = defaults.bool(forKey: Key.stopBelowEnabled)
        stopBelowLevel = defaults.integer(forKey: Key.stopBelowLevel).clamped(to: Self.batteryLevelRange)
        restoreLastSession = defaults.bool(forKey: Key.restoreLastSession)
        lastCustomDuration = defaults.double(forKey: Key.lastCustomDuration).clamped(to: Self.customDurationRange)
        savedSession = defaults.data(forKey: Key.savedSession)
            .flatMap { try? JSONDecoder().decode(SavedSession.self, from: $0) }
    }

    /// Persists and reports a change. Writing the value a property already has does nothing, so a
    /// stepper or text field that re-sends the same number does not restart the cursor helper.
    private func save<Value: Equatable>(_ value: Value, old: Value, _ key: String, _ change: Change) {
        guard value != old else { return }
        defaults.set(value, forKey: key)
        onChange?(change)
    }

    private enum Key {
        static let allowDisplaySleep = "allowDisplaySleep"
        static let jiggleEnabled = "jiggleEnabled"
        static let jiggleInterval = "jiggleInterval"
        static let idleThreshold = "idleThreshold"
        static let showCountdown = "showCountdown"
        static let notifyOnEnd = "notifyOnEnd"
        static let hotKey = "hotKey"
        static let stopOnBattery = "stopOnBattery"
        static let stopBelowEnabled = "stopBelowEnabled"
        static let stopBelowLevel = "stopBelowLevel"
        static let restoreLastSession = "restoreLastSession"
        static let lastCustomDuration = "lastCustomDuration"
        static let savedSession = "savedSession"
    }
}

public extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

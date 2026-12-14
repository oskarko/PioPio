import Foundation
import Observation

/// User preferences, persisted in UserDefaults and observable from SwiftUI.
@MainActor
@Observable
public final class Preferences {
    /// What changed, so the app only re-applies the part that is affected.
    public enum Change: Sendable {
        case displaySleep, cursor, hotKey, battery, statusItem, automation, other
    }

    public static let intervalRange: ClosedRange<TimeInterval> = 5...3600
    public static let thresholdRange: ClosedRange<TimeInterval> = 0...3600
    public static let batteryLevelRange: ClosedRange<Int> = 5...95
    /// Matches what the custom-session view can pick: 5 min to 23 h 55 min.
    public static let customDurationRange: ClosedRange<TimeInterval> = 300...86_100
    /// Total CPU use, in percent of all cores.
    public static let cpuThresholdRange: ClosedRange<Double> = 5...100
    /// Network traffic in and out, in KB/s.
    public static let networkThresholdRange: ClosedRange<Double> = 1...1_000_000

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
    /// Time kept awake per day. Saved by `saveUsageHistory()`, not on every change, because the
    /// app adds to it every second during a session.
    public var usageHistory: UsageHistory

    public func saveUsageHistory() {
        defaults.set(try? JSONEncoder().encode(usageHistory), forKey: Key.usageHistory)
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

    public var menuBarIcon: MenuBarIcon {
        didSet { save(menuBarIcon.rawValue, old: oldValue.rawValue, Key.menuBarIcon, .statusItem) }
    }
    public var recordHistory: Bool {
        didSet { save(recordHistory, old: oldValue, Key.recordHistory, .other) }
    }

    // MARK: Automation rules

    public var appsRuleEnabled: Bool {
        didSet { save(appsRuleEnabled, old: oldValue, Key.appsRuleEnabled, .automation) }
    }
    public var watchedApps: [WatchedApp] {
        didSet { saveCodable(watchedApps, old: oldValue, Key.watchedApps, .automation) }
    }
    public var processRuleEnabled: Bool {
        didSet { save(processRuleEnabled, old: oldValue, Key.processRuleEnabled, .automation) }
    }
    /// Process names or PIDs, one per entry.
    public var watchedProcesses: [String] {
        didSet { save(watchedProcesses, old: oldValue, Key.watchedProcesses, .automation) }
    }
    public var cpuRuleEnabled: Bool {
        didSet { save(cpuRuleEnabled, old: oldValue, Key.cpuRuleEnabled, .automation) }
    }
    /// Percent, within `cpuThresholdRange`.
    public var cpuThreshold: Double {
        didSet {
            let clamped = cpuThreshold.clamped(to: Self.cpuThresholdRange)
            if clamped != cpuThreshold { cpuThreshold = clamped }
            save(clamped, old: oldValue.clamped(to: Self.cpuThresholdRange), Key.cpuThreshold, .automation)
        }
    }
    public var networkRuleEnabled: Bool {
        didSet { save(networkRuleEnabled, old: oldValue, Key.networkRuleEnabled, .automation) }
    }
    /// KB/s, within `networkThresholdRange`.
    public var networkThreshold: Double {
        didSet {
            let clamped = networkThreshold.clamped(to: Self.networkThresholdRange)
            if clamped != networkThreshold { networkThreshold = clamped }
            save(clamped, old: oldValue.clamped(to: Self.networkThresholdRange), Key.networkThreshold, .automation)
        }
    }
    public var calendarRuleEnabled: Bool {
        didSet { save(calendarRuleEnabled, old: oldValue, Key.calendarRuleEnabled, .automation) }
    }
    /// Identifiers of the calendars whose events count. Empty means none.
    public var watchedCalendars: [String] {
        didSet { save(watchedCalendars, old: oldValue, Key.watchedCalendars, .automation) }
    }
    public var scheduleRuleEnabled: Bool {
        didSet { save(scheduleRuleEnabled, old: oldValue, Key.scheduleRuleEnabled, .automation) }
    }
    public var scheduleRules: [ScheduleRule] {
        didSet { saveCodable(scheduleRules, old: oldValue, Key.scheduleRules, .automation) }
    }
    public var displayRuleEnabled: Bool {
        didSet { save(displayRuleEnabled, old: oldValue, Key.displayRuleEnabled, .automation) }
    }
    public var wifiRuleEnabled: Bool {
        didSet { save(wifiRuleEnabled, old: oldValue, Key.wifiRuleEnabled, .automation) }
    }
    /// Network names (SSIDs), matched exactly.
    public var wifiNetworks: [String] {
        didSet { save(wifiNetworks, old: oldValue, Key.wifiNetworks, .automation) }
    }

    public var anyRuleEnabled: Bool {
        appsRuleEnabled || processRuleEnabled || cpuRuleEnabled || networkRuleEnabled
            || calendarRuleEnabled || scheduleRuleEnabled || displayRuleEnabled || wifiRuleEnabled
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
            Key.menuBarIcon: MenuBarIcon.bird.rawValue,
            Key.recordHistory: true,
            Key.cpuThreshold: 50.0,
            Key.networkThreshold: 500.0,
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
        menuBarIcon = MenuBarIcon(rawValue: defaults.string(forKey: Key.menuBarIcon) ?? "") ?? .bird
        recordHistory = defaults.bool(forKey: Key.recordHistory)
        appsRuleEnabled = defaults.bool(forKey: Key.appsRuleEnabled)
        watchedApps = Self.decode([WatchedApp].self, defaults.data(forKey: Key.watchedApps)) ?? []
        processRuleEnabled = defaults.bool(forKey: Key.processRuleEnabled)
        watchedProcesses = defaults.stringArray(forKey: Key.watchedProcesses) ?? []
        cpuRuleEnabled = defaults.bool(forKey: Key.cpuRuleEnabled)
        cpuThreshold = defaults.double(forKey: Key.cpuThreshold).clamped(to: Self.cpuThresholdRange)
        networkRuleEnabled = defaults.bool(forKey: Key.networkRuleEnabled)
        networkThreshold = defaults.double(forKey: Key.networkThreshold).clamped(to: Self.networkThresholdRange)
        calendarRuleEnabled = defaults.bool(forKey: Key.calendarRuleEnabled)
        watchedCalendars = defaults.stringArray(forKey: Key.watchedCalendars) ?? []
        scheduleRuleEnabled = defaults.bool(forKey: Key.scheduleRuleEnabled)
        scheduleRules = Self.decode([ScheduleRule].self, defaults.data(forKey: Key.scheduleRules)) ?? [ScheduleRule()]
        displayRuleEnabled = defaults.bool(forKey: Key.displayRuleEnabled)
        wifiRuleEnabled = defaults.bool(forKey: Key.wifiRuleEnabled)
        wifiNetworks = defaults.stringArray(forKey: Key.wifiNetworks) ?? []
        usageHistory = Self.decode(UsageHistory.self, defaults.data(forKey: Key.usageHistory)) ?? UsageHistory()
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

    private func saveCodable<Value: Codable & Equatable>(_ value: Value, old: Value, _ key: String, _ change: Change) {
        guard value != old else { return }
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
        onChange?(change)
    }

    private static func decode<Value: Decodable>(_ type: Value.Type, _ data: Data?) -> Value? {
        data.flatMap { try? JSONDecoder().decode(type, from: $0) }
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
        static let menuBarIcon = "menuBarIcon"
        static let recordHistory = "recordHistory"
        static let usageHistory = "usageHistory"
        static let appsRuleEnabled = "appsRuleEnabled"
        static let watchedApps = "watchedApps"
        static let processRuleEnabled = "processRuleEnabled"
        static let watchedProcesses = "watchedProcesses"
        static let cpuRuleEnabled = "cpuRuleEnabled"
        static let cpuThreshold = "cpuThreshold"
        static let networkRuleEnabled = "networkRuleEnabled"
        static let networkThreshold = "networkThreshold"
        static let calendarRuleEnabled = "calendarRuleEnabled"
        static let watchedCalendars = "watchedCalendars"
        static let scheduleRuleEnabled = "scheduleRuleEnabled"
        static let scheduleRules = "scheduleRules"
        static let displayRuleEnabled = "displayRuleEnabled"
        static let wifiRuleEnabled = "wifiRuleEnabled"
        static let wifiNetworks = "wifiNetworks"
    }
}

public extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

/// An app that starts a session while it runs.
public struct WatchedApp: Codable, Hashable, Sendable, Identifiable {
    public var bundleID: String
    public var name: String
    public var id: String { bundleID }

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}

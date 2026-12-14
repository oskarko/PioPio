import Foundation
import Testing
@testable import PioPioCore

@Suite("Saved session")
struct SavedSessionTests {
    let now = Date(timeIntervalSinceReferenceDate: 1_000_000)

    @Test func indefiniteResumes() {
        #expect(SavedSession(end: nil).resume(now: now) == .indefinite)
    }

    @Test func timedResumesWithTheRemainingTime() {
        let saved = SavedSession(end: now.addingTimeInterval(600))
        #expect(saved.resume(now: now.addingTimeInterval(100)) == .timed(500))
    }

    @Test func expiredDoesNotResume() {
        let saved = SavedSession.until(now)
        #expect(saved.resume(now: now.addingTimeInterval(5)) == nil)
    }

    @Test func roundTripsThroughJSON() throws {
        for saved in [SavedSession.indefinite, .until(now)] {
            let data = try JSONEncoder().encode(saved)
            #expect(try JSONDecoder().decode(SavedSession.self, from: data) == saved)
        }
    }
}

@Suite("Duration text")
struct DurationTextTests {
    @Test(arguments: [
        (10.0, "10 s"), (60, "1 min"), (90, "1 min 30 s"), (900, "15 min"),
        (3600, "1 h"), (5400, "1 h 30 min"), (3661, "1 h 1 min"), (0, "0 s"),
    ])
    func short(seconds: TimeInterval, expected: String) {
        #expect(DurationText.short(seconds) == expected)
    }

    @Test(arguments: [
        (9.0, "0:09"), (249, "4:09"), (3909, "1:05:09"), (0.2, "0:01"), (-3, "0:00"),
    ])
    func countdown(seconds: TimeInterval, expected: String) {
        #expect(DurationText.countdown(seconds) == expected)
    }
}

@Suite("Hot key presets")
struct HotKeyPresetTests {
    @Test func everyActivePresetHasAKey() {
        for preset in HotKeyPreset.allCases where preset != .off {
            #expect(preset.keyCode != nil)
            #expect(!preset.keyEquivalent.isEmpty)
            #expect(preset.symbol.hasPrefix("⌃⌥⌘"))
        }
        #expect(HotKeyPreset.off.keyCode == nil)
    }

    @Test func presetsAreDistinct() {
        let codes = HotKeyPreset.allCases.compactMap(\.keyCode)
        #expect(Set(codes).count == codes.count)
    }
}

@Suite("Settings")
@MainActor
struct SettingsTests {
    private func makeDefaults() -> UserDefaults {
        let name = "PioPioTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func defaultValues() {
        let settings = Preferences(defaults: makeDefaults())
        #expect(settings.jiggleInterval == 10)
        #expect(settings.idleThreshold == 60)
        #expect(settings.notifyOnEnd)
        #expect(settings.hotKey == .default)
        #expect(settings.savedSession == nil)
    }

    @Test func valuesPersist() {
        let defaults = makeDefaults()
        let settings = Preferences(defaults: defaults)
        settings.jiggleInterval = 30
        settings.hotKey = .controlOptionCommandP
        settings.stopBelowLevel = 35
        settings.savedSession = .indefinite
        let reloaded = Preferences(defaults: defaults)
        #expect(reloaded.jiggleInterval == 30)
        #expect(reloaded.hotKey == .controlOptionCommandP)
        #expect(reloaded.stopBelowLevel == 35)
        #expect(reloaded.savedSession == .indefinite)
    }

    @Test func outOfRangeValuesAreClampedOnLoad() {
        let defaults = makeDefaults()
        defaults.set(0.5, forKey: "jiggleInterval")
        defaults.set(99_999.0, forKey: "idleThreshold")
        defaults.set(1, forKey: "stopBelowLevel")
        defaults.set("bogus", forKey: "hotKey")
        let settings = Preferences(defaults: defaults)
        #expect(settings.jiggleInterval == Preferences.intervalRange.lowerBound)
        #expect(settings.idleThreshold == Preferences.thresholdRange.upperBound)
        #expect(settings.stopBelowLevel == Preferences.batteryLevelRange.lowerBound)
        #expect(settings.hotKey == .default)
    }

    @Test func outOfRangeValuesAreClampedOnSet() {
        let defaults = makeDefaults()
        let settings = Preferences(defaults: defaults)
        var changes: [Preferences.Change] = []
        settings.onChange = { changes.append($0) }
        settings.jiggleInterval = 0
        #expect(settings.jiggleInterval == Preferences.intervalRange.lowerBound)
        // The clamped value is what persists, and onChange fires for the real change.
        #expect(Preferences(defaults: defaults).jiggleInterval == Preferences.intervalRange.lowerBound)
        #expect(changes == [.cursor])
        // Assigning out of range again, landing on the same clamped value, is not a change.
        settings.jiggleInterval = -10
        #expect(changes == [.cursor])
        settings.jiggleInterval = 99_999
        #expect(settings.jiggleInterval == Preferences.intervalRange.upperBound)
        settings.idleThreshold = -5
        #expect(settings.idleThreshold == 0)
        settings.stopBelowLevel = 1
        #expect(settings.stopBelowLevel == Preferences.batteryLevelRange.lowerBound)
        settings.lastCustomDuration = 10
        #expect(settings.lastCustomDuration == 300)
        #expect(Preferences(defaults: defaults).lastCustomDuration == 300)
    }

    @Test func reportsWhatChanged() {
        let settings = Preferences(defaults: makeDefaults())
        var changes: [Preferences.Change] = []
        settings.onChange = { changes.append($0) }
        settings.idleThreshold = 0
        settings.stopOnBattery = true
        settings.hotKey = .off
        #expect(changes == [.cursor, .battery, .hotKey])
    }

    @Test func writingTheSameValueReportsNothing() {
        let settings = Preferences(defaults: makeDefaults())
        var changes: [Preferences.Change] = []
        settings.onChange = { changes.append($0) }
        settings.jiggleInterval = settings.jiggleInterval
        settings.hotKey = settings.hotKey
        settings.stopOnBattery = settings.stopOnBattery
        #expect(changes.isEmpty)
    }
}

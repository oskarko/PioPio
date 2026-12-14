import Foundation
import Testing
@testable import PioPioCore

@Suite("Automation")
struct AutomationTests {
    @Test func startsWhenARuleMatchesAndNothingRuns() {
        var automation = AutomationController()
        do { let result = automation.evaluate(triggered: true, session: nil); #expect(result == .start) }
    }

    @Test func stopsOnlyItsOwnSessions() {
        var automation = AutomationController()
        do { let result = automation.evaluate(triggered: false, session: .automatic); #expect(result == .stop) }
        do { let result = automation.evaluate(triggered: false, session: .manual); #expect(result == .none) }
        do { let result = automation.evaluate(triggered: false, session: nil); #expect(result == .none) }
    }

    @Test func manualSessionsWin() {
        var automation = AutomationController()
        do { let result = automation.evaluate(triggered: true, session: .manual); #expect(result == .none) }
    }

    @Test func userStopSuppressesUntilRulesClear() {
        var automation = AutomationController()
        automation.sessionStoppedByUser(triggered: true)
        do { let result = automation.evaluate(triggered: true, session: nil); #expect(result == .none) }
        do { let result = automation.evaluate(triggered: false, session: nil); #expect(result == .none) }
        do { let result = automation.evaluate(triggered: true, session: nil); #expect(result == .start) }
    }

    @Test func userStopWithoutRulesDoesNotSuppress() {
        var automation = AutomationController()
        automation.sessionStoppedByUser(triggered: false)
        #expect(!automation.suppressed)
        do { let result = automation.evaluate(triggered: true, session: nil); #expect(result == .start) }
    }

    @Test func takesOverWhenAManualSessionFinishes() {
        var automation = AutomationController()
        do { let result = automation.evaluate(triggered: true, session: .manual); #expect(result == .none) }
        do { let result = automation.evaluate(triggered: true, session: nil); #expect(result == .start) }
    }
}

@Suite("Sustained threshold")
struct SustainedThresholdTests {
    let start = Date(timeIntervalSinceReferenceDate: 0)

    @Test func needsTheValueToStayAboveForTheWholeWindow() {
        var meter = SustainedThreshold(threshold: 50, sustain: 30)
        do { let result = meter.update(value: 80, now: start); #expect(!result) }
        do { let result = meter.update(value: 80, now: start.addingTimeInterval(29)); #expect(!result) }
        do { let result = meter.update(value: 80, now: start.addingTimeInterval(30)); #expect(result) }
    }

    @Test func aShortSpikeDoesNotCount() {
        var meter = SustainedThreshold(threshold: 50, sustain: 30)
        meter.update(value: 80, now: start)
        meter.update(value: 10, now: start.addingTimeInterval(10))
        do { let result = meter.update(value: 80, now: start.addingTimeInterval(35)); #expect(!result) }
    }

    @Test func aShortDipDoesNotEndIt() {
        var meter = SustainedThreshold(threshold: 50, sustain: 30)
        meter.update(value: 80, now: start)
        meter.update(value: 80, now: start.addingTimeInterval(30))
        do { let result = meter.update(value: 10, now: start.addingTimeInterval(40)); #expect(result) }
        do { let result = meter.update(value: 90, now: start.addingTimeInterval(50)); #expect(result) }
        do { let result = meter.update(value: 10, now: start.addingTimeInterval(60)); #expect(result) }
        do { let result = meter.update(value: 10, now: start.addingTimeInterval(90)); #expect(!result) }
    }
}

@Suite("Process watch list")
struct ProcessWatchListTests {
    @Test func splitsNamesAndPIDs() {
        let list = ProcessWatchList(["xcodebuild", " 4242 ", "", "Curl", "-3"])
        #expect(list.names == ["xcodebuild", "curl", "-3"])
        #expect(list.pids == [4242])
    }

    @Test func matchesNamesIgnoringCase() {
        let list = ProcessWatchList(["XcodeBuild"])
        #expect(list.matches(runningNames: ["launchd", "xcodebuild"], isAlive: { _ in false }))
        #expect(!list.matches(runningNames: ["launchd"], isAlive: { _ in false }))
    }

    @Test func matchesLivePIDs() {
        let list = ProcessWatchList(["99"])
        #expect(list.matches(runningNames: [], isAlive: { $0 == 99 }))
        #expect(!list.matches(runningNames: [], isAlive: { _ in false }))
    }
}

@Suite("Weekly schedule")
struct WeeklyScheduleTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return calendar
    }()

    /// 2026-12-14 is a Monday.
    func date(day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    @Test func workdayRange() {
        let rule = ScheduleRule()
        #expect(rule.contains(date(day: 14, 9), calendar: calendar))
        #expect(rule.contains(date(day: 14, 17, 29), calendar: calendar))
        #expect(!rule.contains(date(day: 14, 17, 30), calendar: calendar))
        #expect(!rule.contains(date(day: 14, 8, 59), calendar: calendar))
        #expect(!rule.contains(date(day: 19, 10), calendar: calendar)) // Saturday
    }

    @Test func overnightRangeRunsIntoTheNextDay() {
        let rule = ScheduleRule(weekdays: [6], start: 22 * 60, end: 2 * 60) // Friday night
        #expect(rule.contains(date(day: 18, 23), calendar: calendar))
        #expect(rule.contains(date(day: 19, 1, 59), calendar: calendar))
        #expect(!rule.contains(date(day: 19, 2), calendar: calendar))
        #expect(!rule.contains(date(day: 19, 23), calendar: calendar))
        #expect(!rule.contains(date(day: 18, 1), calendar: calendar))
    }

    @Test func sundayNightWrapsToMonday() {
        let rule = ScheduleRule(weekdays: [1], start: 23 * 60, end: 60)
        #expect(rule.contains(date(day: 14, 0, 30), calendar: calendar))
    }

    @Test func equalStartAndEndMeansTheWholeDay() {
        let rule = ScheduleRule(weekdays: [2], start: 0, end: 0)
        #expect(rule.contains(date(day: 14, 0), calendar: calendar))
        #expect(rule.contains(date(day: 14, 23, 59), calendar: calendar))
        #expect(!rule.contains(date(day: 15, 0, 0), calendar: calendar))
    }

    @Test func clampsInvalidValues() {
        let rule = ScheduleRule(weekdays: [0, 3, 9], start: -5, end: 5000)
        #expect(rule.weekdays == [3])
        #expect(rule.start == 0 && rule.end == 1439)
    }

    @Test func roundTripsThroughJSON() throws {
        let rules = [ScheduleRule(), ScheduleRule(weekdays: [1, 7], start: 600, end: 720)]
        let data = try JSONEncoder().encode(rules)
        #expect(try JSONDecoder().decode([ScheduleRule].self, from: data) == rules)
    }
}

@Suite("Usage history")
struct UsageHistoryTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return calendar
    }()

    func date(month: Int = 12, day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    @Test func addsUpPerLocalDay() {
        var history = UsageHistory()
        history.add(seconds: 60, at: date(day: 14, 0), calendar: calendar)
        history.add(seconds: 30, at: date(day: 14, 23), calendar: calendar)
        history.add(seconds: 10, at: date(day: 15, 0), calendar: calendar)
        history.add(seconds: 0, at: date(day: 16), calendar: calendar)
        #expect(history.secondsByDay == ["2026-12-14": 90, "2026-12-15": 10])
    }

    @Test func listsDaysOldestFirstWithGaps() {
        var history = UsageHistory()
        history.add(seconds: 5, at: date(day: 12), calendar: calendar)
        history.add(seconds: 7, at: date(day: 14), calendar: calendar)
        let days = history.days(3, endingAt: date(day: 14), calendar: calendar)
        #expect(days.map(\.seconds) == [5, 0, 7])
        #expect(days.first?.day == calendar.startOfDay(for: date(day: 12)))
    }

    @Test func prunesOldDaysAndClears() {
        var history = UsageHistory()
        history.add(seconds: 1, at: date(month: 1, day: 1), calendar: calendar)
        history.add(seconds: 1, at: date(day: 14), calendar: calendar)
        history.prune(now: date(day: 14), calendar: calendar)
        #expect(history.secondsByDay.keys.sorted() == ["2026-12-14"])
        history.clear()
        #expect(history.isEmpty)
    }
}

@Suite("Menu bar icon")
struct MenuBarIconTests {
    @Test func everyStyleHasBothSymbols() {
        for icon in MenuBarIcon.allCases {
            #expect(icon.symbolName(active: true) != icon.symbolName(active: false))
        }
    }

    @Test func countdownOnlyHidesTheSymbolDuringASession() {
        #expect(!MenuBarIcon.countdownOnly.showsSymbol(active: true))
        #expect(MenuBarIcon.countdownOnly.showsSymbol(active: false))
        #expect(MenuBarIcon.bird.showsSymbol(active: true))
    }
}

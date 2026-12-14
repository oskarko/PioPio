import Testing
@testable import PioPioCore

@Suite("Battery guard")
struct BatteryGuardTests {
    let ac = PowerSnapshot(onBattery: false, level: 80)
    let battery = PowerSnapshot(onBattery: true, level: 80)
    let low = PowerSnapshot(onBattery: true, level: 15)

    @Test("Does nothing while the rule is off")
    func disabled() {
        var guard_ = BatteryGuard(rule: BatteryRule())
        guard_.begin(with: ac)
        #expect(guard_.check(low) == nil)
    }

    @Test("Stops when the Mac switches to battery")
    func switchToBattery() {
        var guard_ = BatteryGuard(rule: BatteryRule(stopOnBattery: true))
        guard_.begin(with: ac)
        #expect(guard_.check(ac) == nil)
        #expect(guard_.check(battery) == .onBattery)
    }

    @Test("A session started on battery keeps running until power comes back and goes again")
    func startedOnBattery() {
        var guard_ = BatteryGuard(rule: BatteryRule(stopOnBattery: true))
        guard_.begin(with: battery)
        #expect(guard_.check(battery) == nil)
        #expect(guard_.check(ac) == nil)
        #expect(guard_.check(battery) == .onBattery)
    }

    @Test("Stops below the chosen level, never on AC power")
    func lowLevel() {
        var guard_ = BatteryGuard(rule: BatteryRule(stopBelowEnabled: true, stopBelowLevel: 20))
        guard_.begin(with: battery)
        #expect(guard_.check(battery) == nil)
        #expect(guard_.check(PowerSnapshot(onBattery: false, level: 10)) == nil)
        #expect(guard_.check(low) == .lowBattery(level: 15))
    }

    @Test("The level is inclusive")
    func inclusiveLevel() {
        let rule = BatteryRule(stopBelowEnabled: true, stopBelowLevel: 20)
        #expect(rule.violation(PowerSnapshot(onBattery: true, level: 20)) == .lowBattery(level: 20))
        #expect(rule.violation(PowerSnapshot(onBattery: true, level: 21)) == nil)
    }

    @Test("Macs without a battery are never stopped")
    func noBattery() {
        var guard_ = BatteryGuard(rule: BatteryRule(stopOnBattery: true))
        guard_.begin(with: nil)
        #expect(guard_.check(nil) == nil)
    }

    @Test("Changing the rule re-arms it against the current reading")
    func ruleChangeRearms() {
        var guard_ = BatteryGuard(rule: BatteryRule())
        guard_.begin(with: battery)
        guard_.begin(rule: BatteryRule(stopOnBattery: true), with: battery)
        #expect(guard_.check(battery) == nil)
    }
}

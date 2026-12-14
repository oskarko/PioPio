import Foundation

@MainActor
final class Settings {
    private let defaults = UserDefaults.standard

    init() {
        defaults.register(defaults: [
            "allowDisplaySleep": false,
            "jiggleEnabled": false,
            "jiggleInterval": 10.0,
            "idleThreshold": 60.0,
        ])
    }

    var allowDisplaySleep: Bool {
        get { defaults.bool(forKey: "allowDisplaySleep") }
        set { defaults.set(newValue, forKey: "allowDisplaySleep") }
    }
    var jiggleEnabled: Bool {
        get { defaults.bool(forKey: "jiggleEnabled") }
        set { defaults.set(newValue, forKey: "jiggleEnabled") }
    }
    var jiggleInterval: TimeInterval {
        get { defaults.double(forKey: "jiggleInterval") }
        set { defaults.set(newValue, forKey: "jiggleInterval") }
    }
    var idleThreshold: TimeInterval {
        get { defaults.double(forKey: "idleThreshold") }
        set { defaults.set(newValue, forKey: "idleThreshold") }
    }
}

import Foundation

/// PíoPío 0.3.1 and earlier shipped as com.dinoroco.piopio. Copies their settings into the
/// current domain once, so an update keeps them.
enum LegacyDefaults {
    private static let legacyDomain = "com.dinoroco.piopio"
    private static let doneKey = "migratedLegacyDefaults"

    static func migrated() -> UserDefaults {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: doneKey) else { return defaults }
        if Bundle.main.bundleIdentifier != legacyDomain,
           let old = defaults.persistentDomain(forName: legacyDomain) {
            for (key, value) in old where defaults.object(forKey: key) == nil {
                defaults.set(value, forKey: key)
            }
        }
        defaults.set(true, forKey: doneKey)
        return defaults
    }
}

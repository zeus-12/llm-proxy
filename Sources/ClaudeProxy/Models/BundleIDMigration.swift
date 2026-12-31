import Foundation

/// One-time copy of the settings saved under the previous bundle identifier,
/// which macOS kept on its blocked menu-bar list.
enum BundleIDMigration {
    private static let previousBundleID = "com.zeus12.llm-proxy"
    private static let marker = "bundleIDMigrated"

    static func run() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: marker) else { return }
        let previous = defaults.persistentDomain(forName: previousBundleID) ?? [:]
        for (key, value) in previous where defaults.object(forKey: key) == nil {
            defaults.set(value, forKey: key)
        }
        defaults.set(true, forKey: marker)
    }
}

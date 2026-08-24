import Foundation
import Observation

/// Single source of truth for user-configurable settings, backed by
/// UserDefaults. Read directly by `ClipboardMonitor` (via injected closures)
/// and `AppDelegate`, and bound to by `SettingsView`.
@Observable
final class AppSettings {
    static let shared = AppSettings()

    var historyLimit: Int {
        didSet { defaults.set(historyLimit, forKey: Keys.historyLimit) }
    }
    var launchAtLogin: Bool {
        didSet {
            defaults.set(launchAtLogin, forKey: Keys.launchAtLogin)
            LoginItemManager.setEnabled(launchAtLogin)
        }
    }
    var playSoundOnCopy: Bool {
        didSet { defaults.set(playSoundOnCopy, forKey: Keys.playSoundOnCopy) }
    }
    var numberHotkeysEnabled: Bool {
        didSet { defaults.set(numberHotkeysEnabled, forKey: Keys.numberHotkeysEnabled) }
    }
    var blacklistedBundleIDs: [String] {
        didSet { defaults.set(blacklistedBundleIDs, forKey: Keys.blacklistedBundleIDs) }
    }
    var excludedTypes: Set<ClipboardItemType> {
        didSet { defaults.set(excludedTypes.map(\.rawValue), forKey: Keys.excludedTypes) }
    }
    var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding) }
    }

    private let defaults: UserDefaults

    private enum Keys {
        static let historyLimit = "historyLimit"
        static let launchAtLogin = "launchAtLogin"
        static let playSoundOnCopy = "playSoundOnCopy"
        static let numberHotkeysEnabled = "numberHotkeysEnabled"
        static let blacklistedBundleIDs = "blacklistedBundleIDs"
        static let excludedTypes = "excludedTypes"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        historyLimit = defaults.object(forKey: Keys.historyLimit) as? Int ?? 50
        launchAtLogin = defaults.bool(forKey: Keys.launchAtLogin)
        playSoundOnCopy = defaults.object(forKey: Keys.playSoundOnCopy) as? Bool ?? true
        numberHotkeysEnabled = defaults.object(forKey: Keys.numberHotkeysEnabled) as? Bool ?? true
        blacklistedBundleIDs = defaults.stringArray(forKey: Keys.blacklistedBundleIDs) ?? []
        let storedTypeNames = defaults.stringArray(forKey: Keys.excludedTypes) ?? []
        excludedTypes = Set(storedTypeNames.compactMap(ClipboardItemType.init(rawValue:)))
        hasCompletedOnboarding = defaults.bool(forKey: Keys.hasCompletedOnboarding)
    }
}

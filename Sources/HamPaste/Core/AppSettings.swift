import AppKit
import Foundation
import Observation

enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    /// `nil` for `.system` — clearing `NSApp.appearance` is what makes AppKit
    /// go back to following the system setting instead of pinning to
    /// whatever was set last.
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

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
    var appearance: AppAppearance {
        didSet {
            defaults.set(appearance.rawValue, forKey: Keys.appearance)
            NSApp.appearance = appearance.nsAppearance
        }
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
        static let appearance = "appearance"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        historyLimit = defaults.object(forKey: Keys.historyLimit) as? Int ?? 50
        launchAtLogin = defaults.bool(forKey: Keys.launchAtLogin)
        playSoundOnCopy = defaults.object(forKey: Keys.playSoundOnCopy) as? Bool ?? false
        numberHotkeysEnabled = defaults.object(forKey: Keys.numberHotkeysEnabled) as? Bool ?? true
        blacklistedBundleIDs = defaults.stringArray(forKey: Keys.blacklistedBundleIDs) ?? []
        let storedTypeNames = defaults.stringArray(forKey: Keys.excludedTypes) ?? []
        excludedTypes = Set(storedTypeNames.compactMap(ClipboardItemType.init(rawValue:)))
        hasCompletedOnboarding = defaults.bool(forKey: Keys.hasCompletedOnboarding)
        appearance = (defaults.string(forKey: Keys.appearance)).flatMap(AppAppearance.init(rawValue:)) ?? .system
    }
}

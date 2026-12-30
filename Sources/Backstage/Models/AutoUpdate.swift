import Foundation

// Kept outside backups: restoring a file must not turn on automatic updates.
enum AutoUpdate {
    static let enabledKey = "BackstageAppAutoUpdate"
    static let runningKey = "BackstageAppAutoUpdateRunning"
    static let dateKey = "BackstageAppAutoUpdateDate"

    static func due(in defaults: UserDefaults, at now: Date = Date()) -> Bool {
        guard defaults.bool(forKey: enabledKey) else { return false }
        guard let last = defaults.object(forKey: dateKey) as? Date else { return true }
        // A date in the future means the clock changed.
        return !(0..<86400).contains(now.timeIntervalSince(last))
    }
}

import Foundation

/// `UserDefaults`-backed persistence for the settings feature. Mirrors the
/// shape of `ReviewHistoryStore`: pure functions that read and write JSON
/// blobs, with a single `clearLocalAccountData()` entry point used by the
/// delete-account flow.
enum SettingsPreferencesStore {
    private static let preferencesKey: String = "settingsPreferences"
    private static let profileKey: String = "settingsProfileSnapshot"
    private static let reviewRecordsKey: String = "reviewSessionRecords"
    private static let legacyReviewSummariesKey: String = "reviewSessionSummaries"
    private static let latestPracticeReviewNotesKey: String = "latestPracticeReviewNotes"
    private static let unreadableBackupSuffix: String = ".unreadableBackup"

    // MARK: - Preferences

    static func loadPreferences() -> SettingsPreferences {
        guard let data = UserDefaults.standard.data(forKey: preferencesKey) else {
            return .default
        }

        do {
            return try JSONDecoder().decode(SettingsPreferences.self, from: data)
        } catch {
            // Preserve unreadable prefs so a future migration can recover them.
            UserDefaults.standard.set(data, forKey: preferencesKey + unreadableBackupSuffix)
            UserDefaults.standard.removeObject(forKey: preferencesKey)
            return .default
        }
    }

    static func savePreferences(_ preferences: SettingsPreferences) {
        guard let data = try? JSONEncoder().encode(preferences) else {
            return
        }
        UserDefaults.standard.set(data, forKey: preferencesKey)
    }

    // MARK: - Profile

    static func loadProfile() -> SettingsProfileSnapshot {
        guard let data = UserDefaults.standard.data(forKey: profileKey) else {
            return .placeholder
        }

        do {
            return try JSONDecoder().decode(SettingsProfileSnapshot.self, from: data)
        } catch {
            UserDefaults.standard.set(data, forKey: profileKey + unreadableBackupSuffix)
            UserDefaults.standard.removeObject(forKey: profileKey)
            return .placeholder
        }
    }

    static func saveProfile(_ profile: SettingsProfileSnapshot) {
        guard let data = try? JSONEncoder().encode(profile) else {
            return
        }
        UserDefaults.standard.set(data, forKey: profileKey)
    }

    // MARK: - Account deletion

    /// Wipes everything user-authored that lives client-side today. Real account
    /// deletion will replace this once Supabase Auth is wired in.
    static func clearLocalAccountData() {
        UserDefaults.standard.removeObject(forKey: preferencesKey)
        UserDefaults.standard.removeObject(forKey: preferencesKey + unreadableBackupSuffix)
        UserDefaults.standard.removeObject(forKey: profileKey)
        UserDefaults.standard.removeObject(forKey: profileKey + unreadableBackupSuffix)
        UserDefaults.standard.removeObject(forKey: reviewRecordsKey)
        UserDefaults.standard.removeObject(forKey: reviewRecordsKey + unreadableBackupSuffix)
        UserDefaults.standard.removeObject(forKey: legacyReviewSummariesKey)
        UserDefaults.standard.removeObject(forKey: legacyReviewSummariesKey + unreadableBackupSuffix)
        UserDefaults.standard.removeObject(forKey: latestPracticeReviewNotesKey)
        CustomScenarioStore.clearStoredScenarios()
    }
}

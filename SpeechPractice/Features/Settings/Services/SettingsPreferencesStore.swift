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
    private static let reviewRecordsBackupKey: String = "reviewSessionRecords.unreadableBackup"
    private static let legacyReviewSummariesBackupKey: String = "reviewSessionSummaries.unreadableBackup"

    // MARK: - Preferences

    static func loadPreferences() -> SettingsPreferences {
        guard let data = UserDefaults.standard.data(forKey: preferencesKey) else {
            return .default
        }

        do {
            return try JSONDecoder().decode(SettingsPreferences.self, from: data)
        } catch {
            // Stored prefs are unreadable (schema drift) — wipe and fall back.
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

    /// Wipes everything that lives client-side today. Real account deletion will
    /// replace this once Supabase Auth is wired in.
    static func clearLocalAccountData() {
        UserDefaults.standard.removeObject(forKey: preferencesKey)
        UserDefaults.standard.removeObject(forKey: profileKey)
        UserDefaults.standard.removeObject(forKey: reviewRecordsKey)
        UserDefaults.standard.removeObject(forKey: legacyReviewSummariesKey)
        UserDefaults.standard.removeObject(forKey: reviewRecordsBackupKey)
        UserDefaults.standard.removeObject(forKey: legacyReviewSummariesBackupKey)
        CustomScenarioStore.clearStoredScenarios()
    }
}

import AVFAudio
import Foundation
import Observation

/// Microphone authorization status surfaced to the Settings UI. Wraps
/// `AVAudioApplication.recordPermission` so views don't import AVFoundation
/// directly.
enum SettingsMicrophonePermission: Equatable {
    case undetermined
    case granted
    case denied

    init(systemValue: AVAudioApplication.recordPermission) {
        switch systemValue {
        case .granted:      self = .granted
        case .denied:       self = .denied
        case .undetermined: self = .undetermined
        @unknown default:   self = .undetermined
        }
    }

    var statusText: String {
        switch self {
        case .granted:      return "Granted"
        case .denied:       return "Denied"
        case .undetermined: return "Not requested yet"
        }
    }

    var needsSystemSettings: Bool {
        self == .denied
    }
}

/// Backs every settings screen. Owns the local profile snapshot, the user
/// preferences, and microphone permission state. All mutations persist to
/// `SettingsPreferencesStore` immediately so changes survive a relaunch.
@Observable
final class SettingsViewModel {
    var profile: SettingsProfileSnapshot
    var preferences: SettingsPreferences
    var microphonePermission: SettingsMicrophonePermission

    init(
        profile: SettingsProfileSnapshot? = nil,
        preferences: SettingsPreferences? = nil
    ) {
        self.profile = profile ?? SettingsPreferencesStore.loadProfile()
        self.preferences = preferences ?? SettingsPreferencesStore.loadPreferences()
        self.microphonePermission = SettingsMicrophonePermission(
            systemValue: AVAudioApplication.shared.recordPermission
        )
    }

    // MARK: - Profile mutations

    func updateFirstName(_ newValue: String) {
        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false, trimmed != profile.firstName else {
            return
        }
        profile.firstName = trimmed
        SettingsPreferencesStore.saveProfile(profile)
    }

    func updateLastName(_ newValue: String) {
        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false, trimmed != profile.lastName else {
            return
        }
        profile.lastName = trimmed
        SettingsPreferencesStore.saveProfile(profile)
    }

    // MARK: - Preferences

    func updateDefaultVoiceGender(_ newValue: PersonaGender) {
        guard preferences.defaultVoiceGender != newValue else { return }
        preferences.defaultVoiceGender = newValue
        SettingsPreferencesStore.savePreferences(preferences)
    }

    func setPracticeRemindersEnabled(_ newValue: Bool) {
        guard preferences.practiceRemindersEnabled != newValue else { return }
        preferences.practiceRemindersEnabled = newValue
        SettingsPreferencesStore.savePreferences(preferences)
    }

    func setStreakAndProgressUpdatesEnabled(_ newValue: Bool) {
        guard preferences.streakAndProgressUpdatesEnabled != newValue else { return }
        preferences.streakAndProgressUpdatesEnabled = newValue
        SettingsPreferencesStore.savePreferences(preferences)
    }

    // MARK: - Microphone permission

    func refreshMicrophonePermission() {
        microphonePermission = SettingsMicrophonePermission(
            systemValue: AVAudioApplication.shared.recordPermission
        )
    }

    /// Requests microphone access if it hasn't been asked yet. No-op once the
    /// user has granted or explicitly denied access; in those cases the user
    /// must change it from iOS Settings.
    func requestMicrophonePermissionIfNeeded() async {
        guard microphonePermission == .undetermined else { return }

        _ = await AVAudioApplication.requestRecordPermission()

        await MainActor.run {
            refreshMicrophonePermission()
        }
    }

    // MARK: - Account actions

    /// Wipes local prefs, profile and review history. Used by the Delete
    /// Account flow until Supabase Auth-driven deletion ships.
    func clearLocalAccountData() {
        SettingsPreferencesStore.clearLocalAccountData()
        profile = .placeholder
        preferences = .default
    }

    /// Logout placeholder. Real session teardown will land once auth is wired.
    func logout() {
        // No local session exists yet, and the UI promises practice history stays on device.
        // Keep this non-destructive until real auth state needs to be cleared.
    }

    // MARK: - App version

    var appVersionDisplay: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "Version \(short) (\(build))"
    }
}

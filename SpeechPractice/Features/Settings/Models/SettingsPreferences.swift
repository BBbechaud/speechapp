import Foundation

/// User-tunable preferences exposed on the Settings screens. Lives entirely in
/// `UserDefaults` for now; future versions will sync to Supabase once accounts
/// ship.
struct SettingsPreferences: Equatable, Codable {
    var defaultVoiceGender: PersonaGender
    var practiceRemindersEnabled: Bool
    var streakAndProgressUpdatesEnabled: Bool

    static let `default` = SettingsPreferences(
        defaultVoiceGender: .female,
        practiceRemindersEnabled: true,
        streakAndProgressUpdatesEnabled: true
    )
}

extension PersonaGender: Codable {}

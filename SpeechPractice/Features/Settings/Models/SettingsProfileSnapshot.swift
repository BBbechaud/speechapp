import Foundation

/// Display-only account fields used by the settings screens until Supabase Auth
/// is wired. Persists locally via `SettingsPreferencesStore` so name edits stick
/// across launches even without a real backend.
struct SettingsProfileSnapshot: Equatable, Codable {
    var firstName: String
    var lastName: String
    var email: String
    var subscriptionPlan: String

    static let placeholder = SettingsProfileSnapshot(
        firstName: "Brian",
        lastName: "Bechaud",
        email: "you@speechpractice.app",
        subscriptionPlan: "Free"
    )
}

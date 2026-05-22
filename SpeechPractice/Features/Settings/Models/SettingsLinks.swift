import Foundation

/// External URLs and contact addresses surfaced from settings. Domains are
/// placeholders today and can be swapped for real marketing/support URLs
/// without touching the views that present them.
enum SettingsLinks {
    static let privacyPolicyURL: URL = url("https://speechpractice.app/privacy")
    static let termsOfUseURL: URL = url("https://speechpractice.app/terms")
    static let appStoreURL: URL = url("https://apps.apple.com/app/speechpractice")

    static let supportEmail: String = "support@speechpractice.app"
    static let feedbackEmail: String = "feedback@speechpractice.app"

    static let shareMessage: String =
        "I've been practicing real-world conversations with SpeechPractice. Try it with me:"

    static func featureRequestMailURL() -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = feedbackEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: "Feature request — SpeechPractice")
        ]
        return components.url
    }

    static func supportMailURL() -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = supportEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: "Help — SpeechPractice")
        ]
        return components.url
    }

    private static func url(_ string: String) -> URL {
        guard let url = URL(string: string) else {
            preconditionFailure("SettingsLinks: invalid URL literal \(string)")
        }
        return url
    }
}

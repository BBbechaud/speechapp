import SafariServices
import SwiftUI

/// Wraps `SFSafariViewController` so legal/help URLs stay inside the app
/// instead of jumping to Safari. Used by Privacy Policy and Terms of Use.
struct SettingsSafariSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let configuration = SFSafariViewController.Configuration()
        configuration.entersReaderIfAvailable = false

        let controller = SFSafariViewController(url: url, configuration: configuration)
        controller.preferredControlTintColor = UIColor(AppColors.primary)
        return controller
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

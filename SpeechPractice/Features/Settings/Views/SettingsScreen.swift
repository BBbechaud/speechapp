import SwiftUI
import UIKit

/// Root settings list. Pushed from the Progress tab gear and hosts links into
/// the focused detail screens (Account, Voice, Notifications, Help) plus
/// inline actions (Share, Request a feature, legal, Log out).
struct SettingsScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = SettingsViewModel()
    @State private var safariURL: SafariURL?
    @State private var showingFeatureRequestFailure: Bool = false
    @State private var showingLogoutConfirmation: Bool = false
    private let onLocalAccountDataCleared: () -> Void

    init(onLocalAccountDataCleared: @escaping () -> Void = {}) {
        self.onLocalAccountDataCleared = onLocalAccountDataCleared
    }

    var body: some View {
        VStack(spacing: 0) {
            SettingsScreenHeader(title: "Settings") { dismiss() }

            ScrollView {
                VStack(spacing: AppSpacing.lg) {
                    primarySection
                    communitySection
                    legalSection
                    logoutSection
                    versionFooter
                }
                .padding(.vertical, AppSpacing.md)
                .padding(.bottom, AppSpacing.xxl)
            }
        }
        .background(AppColors.background)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .navigationSwipeBackEnabled()
        .sheet(item: $safariURL) { url in
            SettingsSafariSheet(url: url.url)
                .ignoresSafeArea()
        }
        .alert("Couldn't open Mail", isPresented: $showingFeatureRequestFailure) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Mail isn't set up on this device. Email \(SettingsLinks.feedbackEmail) directly to share what you'd like to see next.")
        }
        .alert("Log out?", isPresented: $showingLogoutConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Log out", role: .destructive) {
                viewModel.logout()
                dismiss()
            }
        } message: {
            Text("You'll be signed out of this device. Your local practice history will stay on file until you delete your account.")
        }
    }

    // MARK: - Sections

    private var primarySection: some View {
        SettingsSection {
            SettingsNavigationRow(title: "Account") {
                SettingsAccountScreen(
                    viewModel: viewModel,
                    onLocalAccountDataCleared: onLocalAccountDataCleared
                )
            }

            SettingsNavigationRow(title: "Voice settings") {
                SettingsVoiceScreen(viewModel: viewModel)
            }

            SettingsNavigationRow(title: "Notifications") {
                SettingsNotificationsScreen(viewModel: viewModel)
            }
        }
    }

    private var communitySection: some View {
        SettingsSection {
            shareRow

            SettingsNavigationRow(title: "Help and feedback") {
                SettingsHelpScreen()
            }

            SettingsPlainActionRow(
                title: "Request a feature",
                trailingLabel: "EMAIL",
                accessibilityHint: "Opens your mail app with a prefilled feature request."
            ) {
                handleFeatureRequest()
            }
        }
    }

    private var legalSection: some View {
        SettingsSection {
            SettingsPlainActionRow(
                title: "Privacy policy",
                trailingLabel: "OPEN",
                accessibilityHint: "Opens the privacy policy."
            ) {
                safariURL = SafariURL(url: SettingsLinks.privacyPolicyURL)
            }

            SettingsPlainActionRow(
                title: "Terms of use",
                trailingLabel: "OPEN",
                accessibilityHint: "Opens the terms of use."
            ) {
                safariURL = SafariURL(url: SettingsLinks.termsOfUseURL)
            }
        }
    }

    private var logoutSection: some View {
        SettingsSection {
            SettingsPlainActionRow(
                title: "Log out",
                titleColor: AppColors.error,
                accessibilityHint: "Signs you out of this device."
            ) {
                showingLogoutConfirmation = true
            }
        }
    }

    private var versionFooter: some View {
        Text(viewModel.appVersionDisplay)
            .font(AppFonts.label(13, weight: .medium))
            .foregroundStyle(AppColors.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.top, AppSpacing.sm)
            .accessibilityLabel("App version: \(viewModel.appVersionDisplay)")
    }

    // MARK: - Share

    @ViewBuilder
    private var shareRow: some View {
        ShareLink(
            item: SettingsLinks.appStoreURL,
            subject: Text("SpeechPractice"),
            message: Text(SettingsLinks.shareMessage)
        ) {
            HStack(spacing: AppSpacing.sm) {
                Text("Share with others")
                    .font(AppFonts.title(17, weight: .bold))
                    .foregroundStyle(AppColors.textPrimary)

                Spacer(minLength: AppSpacing.sm)

                Text("SHARE")
                    .font(AppFonts.label(13, weight: .bold))
                    .foregroundStyle(AppColors.info)
                    .textCase(.uppercase)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, AppSpacing.base)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressButtonStyle())
        .accessibilityLabel("Share SpeechPractice with others")
        .accessibilityHint("Opens the iOS share sheet.")
    }

    // MARK: - Feature request

    private func handleFeatureRequest() {
        guard let mailURL = SettingsLinks.featureRequestMailURL() else {
            showingFeatureRequestFailure = true
            return
        }

        guard UIApplication.shared.canOpenURL(mailURL) else {
            showingFeatureRequestFailure = true
            return
        }

        UIApplication.shared.open(mailURL)
    }
}

/// `Identifiable` wrapper so `URL` can drive `.sheet(item:)`.
private struct SafariURL: Identifiable {
    let url: URL
    var id: URL { url }
}

#Preview {
    NavigationStack {
        SettingsScreen()
    }
}

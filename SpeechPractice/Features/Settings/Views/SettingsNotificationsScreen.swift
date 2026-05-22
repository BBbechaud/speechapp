import SwiftUI
import UIKit

/// Notification preferences screen. Toggles persist locally; system-level
/// authorization is still managed from iOS Settings via the footer link.
struct SettingsNotificationsScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: SettingsViewModel

    var body: some View {
        VStack(spacing: 0) {
            SettingsScreenHeader(title: "Notifications") { dismiss() }

            ScrollView {
                VStack(spacing: AppSpacing.lg) {
                    togglesSection
                    systemSettingsSection
                }
                .padding(.vertical, AppSpacing.md)
                .padding(.bottom, AppSpacing.xxl)
            }
        }
        .background(AppColors.background)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .navigationSwipeBackEnabled()
    }

    // MARK: - Sections

    private var togglesSection: some View {
        SettingsSection {
            toggleRow(
                title: "Practice reminders",
                subtitle: "A gentle nudge when it's time for today's session.",
                isOn: Binding(
                    get: { viewModel.preferences.practiceRemindersEnabled },
                    set: { viewModel.setPracticeRemindersEnabled($0) }
                )
            )

            toggleRow(
                title: "Streak and progress updates",
                subtitle: "Celebrate streaks, badges, and skill jumps.",
                isOn: Binding(
                    get: { viewModel.preferences.streakAndProgressUpdatesEnabled },
                    set: { viewModel.setStreakAndProgressUpdatesEnabled($0) }
                )
            )
        }
    }

    private var systemSettingsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            SettingsSection {
                SettingsPlainActionRow(
                    title: "Open iOS Settings",
                    trailingLabel: "OPEN",
                    accessibilityHint: "Opens the SpeechPractice section of iOS Settings."
                ) {
                    openSystemSettings()
                }
            }

            Text("Push notifications also need permission in iOS Settings. If you don't see reminders, check that notifications are allowed for SpeechPractice.")
                .font(AppFonts.body(13))
                .foregroundStyle(AppColors.textSecondary)
                .padding(.horizontal, AppSpacing.base)
                .padding(.top, AppSpacing.xs)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Toggle row

    private func toggleRow(
        title: String,
        subtitle: String,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(alignment: .center, spacing: AppSpacing.md) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(AppFonts.title(15, weight: .bold))
                    .foregroundStyle(AppColors.textPrimary)

                Text(subtitle)
                    .font(AppFonts.body(13))
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: AppSpacing.sm)

            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(AppColors.primary)
                .accessibilityLabel(title)
                .accessibilityValue(isOn.wrappedValue ? "On" : "Off")
        }
        .padding(.horizontal, AppSpacing.base)
        .padding(.vertical, AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString),
              UIApplication.shared.canOpenURL(url) else {
            return
        }
        UIApplication.shared.open(url)
    }
}

#Preview {
    NavigationStack {
        SettingsNotificationsScreen(viewModel: SettingsViewModel())
    }
}

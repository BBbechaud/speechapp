import SwiftUI
import UIKit

/// Voice and microphone preferences. Default-voice gender lands in
/// `SettingsPreferences` so future scenario configuration can pick it up.
/// Mic permission status is read live from `AVAudioApplication`.
struct SettingsVoiceScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Bindable var viewModel: SettingsViewModel

    var body: some View {
        VStack(spacing: 0) {
            SettingsScreenHeader(title: "Voice settings") { dismiss() }

            ScrollView {
                VStack(spacing: AppSpacing.lg) {
                    voicePreferenceSection
                    microphoneSection
                }
                .padding(.vertical, AppSpacing.md)
                .padding(.bottom, AppSpacing.xxl)
            }
        }
        .background(AppColors.background)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .navigationSwipeBackEnabled()
        .onAppear {
            viewModel.refreshMicrophonePermission()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                viewModel.refreshMicrophonePermission()
            }
        }
    }

    // MARK: - Voice preference

    private var voicePreferenceSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            sectionTitle("Default voice")

            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Used as the starting voice when you begin a new practice session. You can still switch personas from the scenario screen.")
                    .font(AppFonts.body(14))
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                voiceGenderPicker
            }
            .padding(.horizontal, AppSpacing.base)
            .padding(.vertical, AppSpacing.base)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColors.surface)
        }
    }

    private var voiceGenderPicker: some View {
        HStack(spacing: 0) {
            voiceGenderOption(label: "Female", value: .female)
            voiceGenderOption(label: "Male", value: .male)
        }
        .padding(3)
        .background(AppColors.background, in: Capsule())
        .overlay {
            Capsule()
                .strokeBorder(AppColors.separator, lineWidth: 1)
        }
    }

    private func voiceGenderOption(label: String, value: PersonaGender) -> some View {
        let isSelected = viewModel.preferences.defaultVoiceGender == value

        return Text(label)
            .font(AppFonts.label(14, weight: isSelected ? .bold : .medium))
            .foregroundStyle(isSelected ? AppColors.textPrimary : AppColors.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, AppSpacing.sm)
            .background {
                if isSelected {
                    Capsule()
                        .fill(AppColors.surface)
                        .subtleShadow()
                }
            }
            .contentShape(Capsule())
            .onTapGesture {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    viewModel.updateDefaultVoiceGender(value)
                }
            }
            .accessibilityLabel("\(label) voice")
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Microphone

    private var microphoneSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            sectionTitle("Microphone access")

            SettingsSection {
                SettingsDetailRow(
                    title: "Microphone",
                    value: viewModel.microphonePermission.statusText,
                    actionLabel: "MANAGE",
                    accessibilityHint: viewModel.microphonePermission.needsSystemSettings
                        ? "Opens iOS Settings so you can re-enable microphone access."
                        : "Opens iOS Settings or prompts for microphone access."
                ) {
                    handleMicrophoneTap()
                }
            }

            Text("SpeechPractice needs microphone access to capture your voice during a session. Audio is transcribed in-flight and never stored.")
                .font(AppFonts.body(13))
                .foregroundStyle(AppColors.textSecondary)
                .padding(.horizontal, AppSpacing.base)
                .padding(.top, AppSpacing.xs)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func handleMicrophoneTap() {
        switch viewModel.microphonePermission {
        case .undetermined:
            Task {
                await viewModel.requestMicrophonePermissionIfNeeded()
            }
        case .granted, .denied:
            openSystemSettings()
        }
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString),
              UIApplication.shared.canOpenURL(url) else {
            return
        }
        UIApplication.shared.open(url)
    }

    // MARK: - Helpers

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(AppFonts.label(13, weight: .bold))
            .foregroundStyle(AppColors.textSecondary)
            .textCase(.uppercase)
            .padding(.horizontal, AppSpacing.base)
            .accessibilityAddTraits(.isHeader)
    }
}

#Preview {
    NavigationStack {
        SettingsVoiceScreen(viewModel: SettingsViewModel())
    }
}

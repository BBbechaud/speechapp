import SwiftUI
import UIKit

/// Help and feedback screen. Static FAQ above a contact-support row that opens
/// the user's mail client when available.
struct SettingsHelpScreen: View {
    @Environment(\.dismiss) private var dismiss

    @State private var showingMailFailure: Bool = false

    private let faqs: [FAQItem] = [
        FAQItem(
            question: "Why can't the app hear me?",
            answer: "SpeechPractice needs microphone access to capture your voice. Open Voice settings to check the current status, or grant access from iOS Settings."
        ),
        FAQItem(
            question: "How is my feedback generated?",
            answer: "After a session ends we score your speech across eight communication skills and surface specific notes you can act on next time."
        ),
        FAQItem(
            question: "Where is my data stored?",
            answer: "Practice history and preferences live on this device today. Audio is transcribed in-flight and never saved."
        )
    ]

    var body: some View {
        VStack(spacing: 0) {
            SettingsScreenHeader(title: "Help and feedback") { dismiss() }

            ScrollView {
                VStack(spacing: AppSpacing.lg) {
                    faqSection
                    contactSection
                }
                .padding(.vertical, AppSpacing.md)
                .padding(.bottom, AppSpacing.xxl)
            }
        }
        .background(AppColors.background)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .navigationSwipeBackEnabled()
        .alert("Couldn't open Mail", isPresented: $showingMailFailure) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Mail isn't set up on this device. Email \(SettingsLinks.supportEmail) directly and we'll help out.")
        }
    }

    // MARK: - Sections

    private var faqSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            sectionTitle("Common questions")

            VStack(spacing: 0) {
                ForEach(Array(faqs.enumerated()), id: \.element.id) { index, faq in
                    FAQRow(faq: faq)
                    if index != faqs.count - 1 {
                        SettingsRowSeparator()
                    }
                }
            }
            .background(AppColors.surface)
        }
    }

    private var contactSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            sectionTitle("Still stuck?")

            SettingsSection {
                SettingsPlainActionRow(
                    title: "Contact support",
                    trailingLabel: "EMAIL",
                    accessibilityHint: "Opens your mail app with a prefilled message to support."
                ) {
                    handleSupportTap()
                }
            }
        }
    }

    private func handleSupportTap() {
        guard let mailURL = SettingsLinks.supportMailURL(),
              UIApplication.shared.canOpenURL(mailURL) else {
            showingMailFailure = true
            return
        }
        UIApplication.shared.open(mailURL)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(AppFonts.label(13, weight: .bold))
            .foregroundStyle(AppColors.textSecondary)
            .textCase(.uppercase)
            .padding(.horizontal, AppSpacing.base)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - FAQ

private struct FAQItem: Identifiable {
    let question: String
    let answer: String
    var id: String { question }
}

private struct FAQRow: View {
    let faq: FAQItem

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text(faq.question)
                .font(AppFonts.title(15, weight: .bold))
                .foregroundStyle(AppColors.textPrimary)

            Text(faq.answer)
                .font(AppFonts.body(14))
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, AppSpacing.base)
        .padding(.vertical, AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        SettingsHelpScreen()
    }
}

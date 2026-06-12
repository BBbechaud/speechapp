import SwiftUI

/// Headspace-style account & subscription detail screen. Editable fields
/// (first name, last name) write back through `SettingsViewModel`; the rest
/// surface honest placeholders until Supabase Auth and StoreKit ship.
struct SettingsAccountScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: SettingsViewModel
    let onLocalAccountDataCleared: () -> Void

    @State private var editingField: EditableField?
    @State private var editingText: String = ""
    @State private var placeholderAlert: PlaceholderAlert?
    @State private var deleteStage: DeleteStage = .idle

    init(
        viewModel: SettingsViewModel,
        onLocalAccountDataCleared: @escaping () -> Void = {}
    ) {
        self.viewModel = viewModel
        self.onLocalAccountDataCleared = onLocalAccountDataCleared
    }

    var body: some View {
        VStack(spacing: 0) {
            SettingsScreenHeader(title: "Account & Subscription") { dismiss() }

            ScrollView {
                VStack(spacing: AppSpacing.lg) {
                    identitySection
                    subscriptionSection
                    dangerSection
                }
                .padding(.vertical, AppSpacing.md)
                .padding(.bottom, AppSpacing.xxl)
            }
        }
        .background(AppColors.background)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .navigationSwipeBackEnabled()
        .alert(editingField?.alertTitle ?? "", isPresented: editingFieldBinding) {
            TextField(editingField?.placeholder ?? "", text: $editingText)
                .textInputAutocapitalization(editingField?.autocapitalization ?? .words)
                .autocorrectionDisabled()

            Button("Cancel", role: .cancel) {
                editingField = nil
            }

            Button("Save") {
                applyEditingField()
            }
        } message: {
            Text(editingField?.alertMessage ?? "")
        }
        .alert(item: $placeholderAlert) { alert in
            Alert(
                title: Text(alert.title),
                message: Text(alert.message),
                dismissButton: .default(Text("OK"))
            )
        }
        .alert("Delete account?", isPresented: deleteWarningBinding) {
            Button("Cancel", role: .cancel) {
                deleteStage = .idle
            }
            Button("Continue", role: .destructive) {
                deleteStage = .confirm
            }
        } message: {
            Text("Account-based deletion arrives with sign-in. For now this clears your local profile, preferences, custom scenarios, practice history, and notes on this device only.")
        }
        .alert("Are you sure?", isPresented: deleteConfirmBinding) {
            Button("Cancel", role: .cancel) {
                deleteStage = .idle
            }
            Button("Delete local data", role: .destructive) {
                viewModel.clearLocalAccountData()
                onLocalAccountDataCleared()
                deleteStage = .idle
                dismiss()
            }
        } message: {
            Text("This removes your local profile, preferences, custom scenarios, saved practice sessions, and notes. You can't undo it.")
        }
    }

    // MARK: - Sections

    private var identitySection: some View {
        SettingsSection {
            SettingsDetailRow(
                title: "First name",
                value: viewModel.profile.firstName,
                actionLabel: "EDIT"
            ) {
                beginEditing(.firstName)
            }

            SettingsDetailRow(
                title: "Last name",
                value: viewModel.profile.lastName,
                actionLabel: "EDIT"
            ) {
                beginEditing(.lastName)
            }

            SettingsDetailRow(
                title: "Email address",
                value: viewModel.profile.email,
                actionLabel: "MANAGE"
            ) {
                placeholderAlert = PlaceholderAlert(
                    title: "Account linking coming soon",
                    message: "Changing your email lands with sign-in. For now SpeechPractice is local-only."
                )
            }

            SettingsDetailRow(
                title: "Password (8+ characters)",
                value: "••••••••",
                actionLabel: "EDIT"
            ) {
                placeholderAlert = PlaceholderAlert(
                    title: "Password sign-in coming soon",
                    message: "Password management arrives with the full account experience."
                )
            }
        }
    }

    private var subscriptionSection: some View {
        SettingsSection {
            SettingsDetailRow(
                title: "Subscription details",
                value: viewModel.profile.subscriptionPlan,
                actionLabel: "MANAGE"
            ) {
                placeholderAlert = PlaceholderAlert(
                    title: "Subscriptions coming soon",
                    message: "Plans, upgrades, and renewal management will live here once paid tiers launch."
                )
            }
        }
    }

    private var dangerSection: some View {
        SettingsSection {
            SettingsDetailRow(
                title: "Delete account",
                value: nil,
                actionLabel: "DELETE",
                actionColor: AppColors.error,
                accessibilityHint: "Two-step confirmation to clear local account data."
            ) {
                deleteStage = .warning
            }
        }
    }

    // MARK: - Editing

    private func beginEditing(_ field: EditableField) {
        editingText = field.currentValue(in: viewModel)
        editingField = field
    }

    private func applyEditingField() {
        guard let field = editingField else { return }
        switch field {
        case .firstName:
            viewModel.updateFirstName(editingText)
        case .lastName:
            viewModel.updateLastName(editingText)
        }
        editingField = nil
    }

    private var editingFieldBinding: Binding<Bool> {
        Binding(
            get: { editingField != nil },
            set: { isPresented in
                if isPresented == false {
                    editingField = nil
                }
            }
        )
    }

    private var deleteWarningBinding: Binding<Bool> {
        Binding(
            get: { deleteStage == .warning },
            set: { isPresented in
                if isPresented == false, deleteStage == .warning {
                    deleteStage = .idle
                }
            }
        )
    }

    private var deleteConfirmBinding: Binding<Bool> {
        Binding(
            get: { deleteStage == .confirm },
            set: { isPresented in
                if isPresented == false, deleteStage == .confirm {
                    deleteStage = .idle
                }
            }
        )
    }
}

// MARK: - Editable fields

private enum EditableField: Identifiable {
    case firstName
    case lastName

    var id: String {
        switch self {
        case .firstName: return "firstName"
        case .lastName:  return "lastName"
        }
    }

    var alertTitle: String {
        switch self {
        case .firstName: return "Edit first name"
        case .lastName:  return "Edit last name"
        }
    }

    var alertMessage: String {
        "Update what's shown on your profile and feedback screens."
    }

    var placeholder: String {
        switch self {
        case .firstName: return "First name"
        case .lastName:  return "Last name"
        }
    }

    var autocapitalization: TextInputAutocapitalization {
        .words
    }

    func currentValue(in viewModel: SettingsViewModel) -> String {
        switch self {
        case .firstName: return viewModel.profile.firstName
        case .lastName:  return viewModel.profile.lastName
        }
    }
}

// MARK: - Placeholder alert

private struct PlaceholderAlert: Identifiable {
    let title: String
    let message: String
    var id: String { title }
}

// MARK: - Delete stage

private enum DeleteStage {
    case idle
    case warning
    case confirm
}

#Preview {
    NavigationStack {
        SettingsAccountScreen(viewModel: SettingsViewModel())
    }
}

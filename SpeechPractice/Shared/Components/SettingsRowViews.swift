import SwiftUI

// MARK: - Header

/// Custom screen header used on all settings screens.
/// Mirrors the `ProfileSkillDetailScreen` / current `SettingsScreen` stub style:
/// centered title with a `NavigationBackButton` pinned to the leading edge.
struct SettingsScreenHeader: View {
    let title: String
    let onBack: () -> Void

    var body: some View {
        ZStack {
            Text(title)
                .font(AppFonts.title(20, weight: .bold))
                .foregroundStyle(AppColors.textPrimary)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)

            HStack {
                NavigationBackButton(action: onBack)

                Spacer()
            }
        }
        .padding(.horizontal, AppSpacing.base)
        .padding(.top, AppSpacing.sm)
        .padding(.bottom, AppSpacing.md)
    }
}

// MARK: - Section container

/// White, full-bleed list block for settings rows. Adds a hairline separator
/// between adjacent rows so callers can drop rows in without managing dividers.
struct SettingsSection<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            _VariadicSettingsRows(content: content)
        }
        .background(AppColors.surface)
    }
}

/// Internal helper that walks the section's child views and injects hairline
/// separators between them. Keeps `SettingsSection` callsites free of divider
/// bookkeeping.
private struct _VariadicSettingsRows<Content: View>: View {
    let content: Content

    var body: some View {
        _VariadicView.Tree(_SettingsRowsLayout()) {
            content
        }
    }
}

private struct _SettingsRowsLayout: _VariadicView_UnaryViewRoot {
    func body(children: _VariadicView.Children) -> some View {
        VStack(spacing: 0) {
            let last = children.last?.id
            ForEach(children) { child in
                child
                if child.id != last {
                    SettingsRowSeparator()
                }
            }
        }
    }
}

// MARK: - Separator

struct SettingsRowSeparator: View {
    var inset: CGFloat = AppSpacing.base

    var body: some View {
        Rectangle()
            .fill(AppColors.separator)
            .frame(height: 0.5)
            .padding(.leading, inset)
    }
}

// MARK: - Row chrome

private struct SettingsRowChrome<Content: View>: View {
    let minHeight: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .padding(.horizontal, AppSpacing.base)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: minHeight)
            .contentShape(Rectangle())
    }
}

// MARK: - Navigation row

/// Drill-in row: bold title and a trailing chevron. Tapping pushes the
/// destination onto the enclosing `NavigationStack`.
struct SettingsNavigationRow<Destination: View>: View {
    let title: String
    var accessibilityHint: String? = nil
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink {
            destination()
        } label: {
            SettingsRowChrome(minHeight: 60) {
                HStack(spacing: AppSpacing.sm) {
                    Text(title)
                        .font(AppFonts.title(17, weight: .bold))
                        .foregroundStyle(AppColors.textPrimary)

                    Spacer(minLength: AppSpacing.sm)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppColors.textTertiary)
                }
            }
        }
        .buttonStyle(PressButtonStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(accessibilityHint ?? "")
    }
}

// MARK: - Plain action row

/// Inline action row used for Share, Log out, Request a feature, etc.
/// Bold title; no chevron. An optional uppercase trailing label is supported
/// for rows that read as an action ("LOG OUT").
struct SettingsPlainActionRow: View {
    let title: String
    var titleColor: Color = AppColors.textPrimary
    var trailingLabel: String? = nil
    var trailingColor: Color = AppColors.info
    var accessibilityHint: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            SettingsRowChrome(minHeight: 60) {
                HStack(spacing: AppSpacing.sm) {
                    Text(title)
                        .font(AppFonts.title(17, weight: .bold))
                        .foregroundStyle(titleColor)

                    Spacer(minLength: AppSpacing.sm)

                    if let trailingLabel {
                        Text(trailingLabel)
                            .font(AppFonts.label(13, weight: .bold))
                            .foregroundStyle(trailingColor)
                            .textCase(.uppercase)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .buttonStyle(PressButtonStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(accessibilityHint ?? "")
    }
}

// MARK: - Detail row (Headspace account style)

/// Account-style row: bold title, optional value beneath it, and an uppercase
/// trailing action label ("EDIT" / "MANAGE" / "DELETE") that acts as the tap
/// target for the entire row.
struct SettingsDetailRow: View {
    let title: String
    let value: String?
    let actionLabel: String
    var actionColor: Color = AppColors.info
    var accessibilityHint: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            SettingsRowChrome(minHeight: 72) {
                HStack(alignment: .center, spacing: AppSpacing.sm) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(AppFonts.title(15, weight: .bold))
                            .foregroundStyle(AppColors.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)

                        if let value, value.isEmpty == false {
                            Text(value)
                                .font(AppFonts.body(15))
                                .foregroundStyle(AppColors.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                    }

                    Spacer(minLength: AppSpacing.sm)

                    Text(actionLabel)
                        .font(AppFonts.label(13, weight: .bold))
                        .foregroundStyle(actionColor)
                        .textCase(.uppercase)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, AppSpacing.sm)
            }
        }
        .buttonStyle(PressButtonStyle())
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(accessibilityHint ?? "\(actionLabel.lowercased()) \(title.lowercased())")
    }

    private var accessibilityLabel: String {
        if let value, value.isEmpty == false {
            return "\(title), \(value)"
        }
        return title
    }
}

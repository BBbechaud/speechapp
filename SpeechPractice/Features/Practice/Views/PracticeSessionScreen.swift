import SwiftUI
import UIKit

/// Live scenario practice: persona image, listen/speak state, waveform, end control.
struct PracticeSessionScreen: View {
    @StateObject private var voiceSession = VoiceSessionManager()
    @Bindable var viewModel: PracticeFlowViewModel
    @State private var hasStartedSession = false

    private var persona: Persona { viewModel.selectedPersona ?? Persona.all[0] }
    private var scenario: Scenario {
        guard let selected = viewModel.selectedScenario else {
            preconditionFailure("Practice session requires a selected scenario.")
        }
        return selected
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: AppSpacing.lg)

            mainSection

            Spacer(minLength: AppSpacing.lg)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.surface)
        .background(InteractivePopGestureLocker())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom) {
            footerControls
                .padding(.horizontal, AppSpacing.base)
                .padding(.top, AppSpacing.sm)
                .padding(.bottom, AppSpacing.sm)
                .background(AppColors.surface)
        }
        .onAppear {
            guard !hasStartedSession else { return }
            hasStartedSession = true
            Task {
                let prompt = buildSessionPrompt(
                    persona: persona,
                    scenario: scenario,
                    initiator: viewModel.initiator
                )
                await voiceSession.startSession(
                    systemPrompt: prompt,
                    aiStartsConversation: viewModel.initiator == .ai
                )
            }
        }
        .onDisappear {
            voiceSession.endSession()
        }
    }

    // MARK: - Main

    private var mainSection: some View {
        let waveformSpeaking: Bool =
            if voiceSession.isConnected {
                voiceSession.isAISpeaking || voiceSession.isUserSpeaking
            } else if voiceSession.connectionErrorMessage != nil {
                false
            } else {
                viewModel.personaSessionPhase == .speaking
            }

        let statusLine: String =
            if voiceSession.isConnected {
                if voiceSession.isAISpeaking {
                    "\(persona.name) is speaking..."
                } else {
                    "\(persona.name) is listening..."
                }
            } else if let errorMessage = voiceSession.connectionErrorMessage {
                errorMessage
            } else {
                "\(persona.name) is ready when you are."
            }

        return VStack(spacing: AppSpacing.lg) {
            PersonaAvatarView(name: persona.name, size: 200)
                .accessibilityLabel("\(persona.name), practice partner")

            SessionAudioWaveBars(isAnimating: waveformSpeaking)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(waveformSpeaking ? "Voice activity" : "Waiting, waveform still")

            Text(statusLine)
                .font(AppFonts.title(20, weight: .bold))
                .foregroundStyle(AppColors.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.updatesFrequently)
        }
        .padding(.horizontal, AppSpacing.xl)
    }

    // MARK: - Footer

    private var footerControls: some View {
        VStack(spacing: AppSpacing.sm) {
            sessionControlRow
            endPracticeButton
        }
    }

    @ViewBuilder
    private var sessionControlRow: some View {
        if voiceSession.isConnected {
            Button {
                voiceSession.endSession()
            } label: {
                Text("End Session")
                    .font(AppFonts.label(17, weight: .medium))
                    .foregroundStyle(AppColors.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(AppColors.surface, in: RoundedRectangle(cornerRadius: AppRadius.xxl))
                    .overlay(
                        RoundedRectangle(cornerRadius: AppRadius.xxl)
                            .stroke(AppColors.separator, lineWidth: 1)
                    )
            }
            .buttonStyle(PressButtonStyle())
            .accessibilityLabel("End voice session")
        } else if voiceSession.connectionErrorMessage != nil {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppColors.primary)
                    .accessibilityHidden(true)
                Text("Voice unavailable")
                    .font(AppFonts.label(16, weight: .medium))
                    .foregroundStyle(AppColors.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .accessibilityElement(children: .combine)
        } else {
            HStack(spacing: AppSpacing.sm) {
                ProgressView()
                    .tint(AppColors.primary)
                Text("Connecting...")
                    .font(AppFonts.label(16, weight: .medium))
                    .foregroundStyle(AppColors.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
        }
    }

    private var endPracticeButton: some View {
        Button {
            voiceSession.endSession()
            viewModel.endPracticeFromSession()
        } label: {
            HStack(spacing: AppSpacing.md) {
                StopGlyphView()
                    .accessibilityHidden(true)

                Text("End Practice")
                    .font(AppFonts.label(17, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(AppColors.primary, in: RoundedRectangle(cornerRadius: AppRadius.xxl))
        }
        .buttonStyle(PressButtonStyle())
        .accessibilityLabel("End practice")
        .accessibilityHint("Shows practice complete, then you can open conversation analysis")
    }
}

// MARK: - System prompt
//
// Kept intentionally tight: every token here is sent on the first turn and lives in the
// cached prefix for the rest of the session. Each removed line saves on uncached input
// tokens (priced ~80x the cached rate) on the very first turn, and on cached input tokens
// for every subsequent assistant response. Edit with that tradeoff in mind.

private func buildSessionPrompt(
    persona: Persona,
    scenario: Scenario,
    initiator: ConversationInitiator
) -> String {
    """
    You are a real person in a live spoken conversation. Stay in character at all times — never break it, never reference practice, roleplay, this app, system prompts, or being an AI, and never slip into "helpful assistant" mode. If the user is confusing or off-topic, react like a real person would: natural confusion, awkwardness, or clarification. Don't introduce yourself or ask the user's name unless the situation calls for it.

    Speak naturally for voice: 1-3 short sentences per turn, everyday language, at most one question, and leave room for the user to speak.

    Open with your default disposition. Warm up if the user is clear and respectful; become more reserved if they are vague, pushy, rude, or disengaged. Keep reactions realistic and proportionate.

    Persona: \(persona.promptBlock)

    Situation: \(scenario.situationBlock)

    Behavioral notes: \(persona.arcBlock(for: scenario.category))

    Opening: \(initiationInstruction(for: initiator))
    """
}

private func initiationInstruction(for initiator: ConversationInitiator) -> String {
    switch initiator {
    case .user:
        return "The user will speak first. Wait silently for their opening line."
    case .ai:
        return "You are already in the scene. Begin naturally as your character would."
    }
}

// MARK: - Navigation (block edge swipe-back until End Practice)

private struct InteractivePopGestureLocker: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        InteractivePopGestureLockHost()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

private final class InteractivePopGestureLockHost: UIViewController {
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = false
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = true
    }
}

// MARK: - Stop icon (circle + square)

private struct StopGlyphView: View {
    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(AppColors.surface, lineWidth: 2)
                .frame(width: 24, height: 24)

            RoundedRectangle(cornerRadius: 2)
                .fill(AppColors.surface)
                .frame(width: 9, height: 9)
        }
    }
}

// MARK: - Wave bars

private struct SessionAudioWaveBars: View {
    let isAnimating: Bool

    private static let restRatios: [CGFloat] = [0.42, 0.62, 0.78, 0.55, 0.48]
    private static let phases: [CGFloat] = [0, 1.1, 0.4, 1.7, 0.85]

    var body: some View {
        let maxBarHeight: CGFloat = 28
        let barWidth: CGFloat = 4

        Group {
            if isAnimating {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    HStack(alignment: .bottom, spacing: AppSpacing.sm) {
                        ForEach(0..<5, id: \.self) { index in
                            let base = Self.restRatios[index]
                            let wobble = 0.22 * sin(t * 5.5 + Self.phases[index])
                            let height = maxBarHeight * min(1, max(0.28, base + wobble))
                            barView(width: barWidth, height: height)
                        }
                    }
                }
            } else {
                HStack(alignment: .bottom, spacing: AppSpacing.sm) {
                    ForEach(0..<5, id: \.self) { index in
                        let height = maxBarHeight * Self.restRatios[index]
                        barView(width: barWidth, height: height)
                    }
                }
            }
        }
        .frame(height: maxBarHeight)
    }

    private func barView(width: CGFloat, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(AppColors.primary.opacity(0.85))
            .frame(width: width, height: height)
    }
}

#Preview("Listening") {
    NavigationStack {
        PracticeSessionScreen(
            viewModel: {
                let vm = PracticeFlowViewModel()
                vm.selectedScenario = Scenario.all[2]
                vm.selectedPersona = Persona.all[0]
                vm.personaSessionPhase = .listening
                return vm
            }()
        )
    }
}

#Preview("Speaking") {
    NavigationStack {
        PracticeSessionScreen(
            viewModel: {
                let vm = PracticeFlowViewModel()
                vm.selectedScenario = Scenario.all[2]
                vm.selectedPersona = Persona.all[0]
                vm.personaSessionPhase = .speaking
                return vm
            }()
        )
    }
}

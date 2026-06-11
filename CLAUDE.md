# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Run

This is a native iOS app. There is no CLI build command — open `SpeechPractice.xcodeproj` in Xcode and use `⌘R` to run and `⌘B` to build. Target: **SpeechPractice**, deployment target **iOS 17.0**.

### Local Secrets Setup

Add `SpeechPractice/Configuration/Secrets.local.xcconfig` (gitignored). It must define bundle ID, Apple team ID, Supabase URL/key, PostHog host/token, and the three PostHog `YES`/`NO` flags. See **Configuration And Secrets** in `AGENTS.md` for the key list. `Base.xcconfig` only includes this file and shared version/deployment settings — never commit secrets to `Base.xcconfig`.

### Adding New Files to the Project

Files created on disk must be manually added to the Xcode target. Drag them into the Project Navigator and confirm **"Add to target: SpeechPractice"**. Forgetting this step causes "cannot find type" compile errors even though the file exists.

## Architecture

### Module Structure

```
SpeechPractice/
  App/                  Entry point, RootTabView, AppConfiguration
  Features/             One folder per product area
    Practice/           
      Models/           ScenarioData (Scenario, Persona, PracticeTip static data)
      ViewModels/       PracticeFlowViewModel (@Observable, owns NavigationPath)
      Views/            PracticeHomeScreen → ScenarioConfigScreen → PracticePrimerScreen
    Onboarding/
    Review/
    Progress/
  Shared/
    DesignSystem/       AppTheme.swift — all design tokens (colors, fonts, spacing, radii)
    Components/         Reusable views: PrimaryButton, DifficultyBadge, PersonaAvatarView
    Models/             PracticeConfigurationModels — typed ID structs, enums shared across features
    Voice/Contracts/    VoiceConversationContracts — the Swift protocol boundary for the voice layer
```

### Navigation

Each feature that owns a multi-screen flow uses a single `@Observable` ViewModel with a `NavigationPath` of a typed `Route` enum. The root `NavigationStack` lives in the feature's home screen, not in `RootTabView`. This keeps tab switching clean and lets each feature manage its own back stack.

Example: `PracticeFlowViewModel` owns `navigationPath: [PracticeRoute]` and the stack in `PracticeHomeScreen`. Calling `viewModel.select(scenario:)` pushes `.configure`; `viewModel.confirmConfig()` pushes `.primer`.

### Design System

`AppTheme.swift` is the single source of truth for all visual constants. Never use hardcoded colors, font sizes, or spacing values inline — always pull from `AppColors`, `AppFonts`, `AppSpacing`, or `AppRadius`.

Key patterns:
- `AppColors.primary` = `#E8632A` (Sunset orange — main brand color for CTAs and hero moments)
- `AppColors.accent` = `#7B6BD1` (Indigo purple — supporting accent for streaks, info, and secondary brand moments)
- `AppFonts.display`, `AppFonts.title`, and `AppFonts.body` use DM Sans; `AppFonts.label` keeps rounded system type
- `.cardShadow()` / `.subtleShadow()` — apply via View extension, never raw `.shadow()`
- `PressButtonStyle` / `.pressScale()` — spring 0.97 scale on all tappable elements; use consistently

### Voice Layer

`VoiceConversationContracts.swift` still defines the protocol-only boundary (`VoiceConversationProviding` + `VoiceConversationSession`) for future provider swaps. The active runtime is **OpenAI Realtime speech-to-speech** (`gpt-realtime-2`) implemented in `Shared/Voice/Providers/VoiceSessionManager.swift` — `URLSessionWebSocketTask` to `wss://api.openai.com/v1/realtime`, PCM16 @ 24 kHz both directions via `AVAudioEngine`, with `AVAudioInputNode.setVoiceProcessingEnabled(true)` for hardware AEC so the persona's audio doesn't bleed back into the mic and self-interrupt VAD.

**OpenAI API source of truth: https://developers.openai.com/api/docs.** Always consult those docs (or query the `context7` MCP server with library ID `/websites/developers_openai_api`) before changing the Realtime event shapes, model strings, or audio config — the GA schema is meaningfully different from the older beta. Never put provider API keys in xcconfig files, Info.plist, or bundled resources. Local debugging may read `OPENAI_API_KEY` from the Xcode scheme launch environment only until a server-issued short-lived credential flow exists.

### Configuration

App product configuration is injected via xcconfig → `Info.plist` → `AppConfiguration.load(from: .main)` at startup. `AppConfiguration` validates that no placeholder `__VALUE__` strings remain. Adding a new non-secret config value requires: xcconfig entry → `Info.plist` key → property in `AppConfiguration` → `requiredString/requiredBool/requiredHTTPSURL` call in `load(from:)`.

## Conventions

- **`@Observable`** for all ViewModels (not `ObservableObject`)
- Views are structs; state lives in ViewModels or local `@State`
- Persona avatar images are placeholder `PersonaAvatarView` (initials) — real assets replace them without API changes
- Entrance animations follow the stagger pattern in existing screens: `appeared` bool flipped in `.onAppear`, each element gets `.delay(0.05 * index)`
- Tab labels: **Learn**, **Practice**, **Progress** (Feedback session history now lives inside the Progress tab as the **History** inner segmented tab)

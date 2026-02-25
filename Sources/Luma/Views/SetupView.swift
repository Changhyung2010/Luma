import SwiftUI

struct SetupView: View {
    @EnvironmentObject var audio: AudioManager
    @EnvironmentObject var haptics: HapticsManager
    @Environment(\.dismiss) private var close
    @Environment(\.accessibilityReduceMotion) private var osReduceMotion
    @Environment(\.appTheme) private var theme
    @Environment(\.horizontalSizeClass) private var sizeClass

    @AppStorage(AppSettingsKeys.hasCompletedSetup) private var didFinishSetup = false
    @AppStorage(AppSettingsKeys.voiceGuidanceEnabled) private var voiceOn = true
    @AppStorage(AppSettingsKeys.soundEffectsEnabled) private var soundsOn = true
    @AppStorage(AppSettingsKeys.hapticsEnabled) private var tapsOn = true
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var reduceMotionOn = false
    @AppStorage(AppSettingsKeys.largerControlsEnabled) private var bigControlsOn = false
    @AppStorage(AppSettingsKeys.uiScaleMode) private var uiScaleValue = UIScaleMode.normal.rawValue
    @AppStorage(AppSettingsKeys.preferredLanguage) private var languageCode = AppLanguage.english.rawValue
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastOn = false
    @AppStorage(AppSettingsKeys.darkModeEnabled) private var darkModeOn = false
    @AppStorage(AppSettingsKeys.simplifiedModeEnabled) private var simpleModeOn = false

    @State private var didFadeIn = false

    let canClose: Bool

    private var shouldUseReducedMotion: Bool {
        osReduceMotion || reduceMotionOn
    }

    private var uiScale: UIScaleMode { UIScaleMode(rawValue: uiScaleValue) ?? .normal }
    private var language: AppLanguage { AppLanguage(rawValue: languageCode) ?? .english }
    private var buttonYPadding: CGFloat { bigControlsOn ? 16 : 12 }
    private var buttonMinHeight: CGFloat { bigControlsOn ? 56 : 44 }

    private var cardColor: Color {
        highContrastOn ? Color(.systemBackground) : theme.secondaryGroupedBackground
    }

    private var innerCardColor: Color {
        highContrastOn ? Color(.systemBackground) : theme.groupedBackground
    }

    private var borderColor: Color {
        highContrastOn ? Color.primary.opacity(0.7) : theme.separatorColor
    }

    private var borderWidth: CGFloat { highContrastOn ? 1.6 : 1 }

    private var pageBackgroundColor: Color {
        highContrastOn ? Color(.systemBackground) : theme.groupedBackground
    }

    var body: some View {
        ZStack {
            background

            AdaptiveScreenScroll(topPadding: 22, bottomPadding: 32) {
                VStack(spacing: 18) {
                    topSection
                    stepsSection
                    optionsSection
                    saveButtons
                }
                .centeredContentWidth()
                .opacity(didFadeIn ? 1 : 0)
                .offset(y: didFadeIn || shouldUseReducedMotion ? 0 : 14)
                .animation(shouldUseReducedMotion ? nil : .easeOut(duration: 0.45), value: didFadeIn)
            }
        }
        .onAppear {
            if !didFadeIn {
                didFadeIn = true
            }
            syncScale()
            if !didFinishSetup {
                let announcement = AppLocalizer.text("Welcome to Luma. Let's do a quick setup.")
                audio.speak(announcement)
            }
        }
        .onValueChange(of: uiScaleValue) { _ in
            syncScale()
        }
    }

    private var background: some View {
        pageBackgroundColor
            .ignoresSafeArea()
    }

    private var topSection: some View {
        makeSectionCard(cornerRadius: 24) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(theme.accentColor.opacity(0.16))
                            .frame(width: 52, height: 52)

                        Image(systemName: "leaf.fill")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(theme.accentColor)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Set up your comfort")
                            .font(.largeTitle.bold())
                            .fixedSize(horizontal: false, vertical: true)

                        Text("A calm one-minute setup before your first session.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 0)

                    if canClose {
                        Button {
                            close()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.headline.weight(.bold))
                                .padding(bigControlsOn ? 14 : 10)
                                .background(innerCardColor)
                                .clipShape(Circle())
                                .overlay {
                                    Circle()
                                        .stroke(borderColor, lineWidth: borderWidth)
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Close setup")
                    }
                }
            }
        }
    }

    private var stepsSection: some View {
        makeSectionCard {
            VStack(alignment: .leading, spacing: 14) {
                Text("Daily Wellness Routine")
                    .font(.headline)
                Text("A gentle daily flow with adaptive pacing.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                SetupStepCard(
                    stepNo: 1,
                    symbol: "play.fill",
                    headline: "Start Your Daily Session",
                    detailText: "Complete five short exercises covering working memory, attention, flexibility, and language."
                )

                SetupStepCard(
                    stepNo: 2,
                    symbol: "chart.bar.fill",
                    headline: "Review Domain Indexes",
                    detailText: "Track Memory, Attention, Language, and Flexibility indexes with baseline-aware z-scores."
                )

                SetupStepCard(
                    stepNo: 3,
                    symbol: "flame.fill",
                    headline: "Explore Your Progress Over Time",
                    detailText: "Weekly and monthly summaries highlight your consistency and cognitive wellness trends."
                )
            }
        }
    }

    private var optionsSection: some View {
        makeSectionCard {
            VStack(alignment: .leading, spacing: 16) {
                Text("Setup Your Experience")
                    .font(.headline)

                Text("You can change all of these later in Settings.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text("Audio & Touch")
                    .font(.headline)
                    .foregroundStyle(.secondary)

                AccessibilityToggleRow(
                    symbol: "speaker.wave.2.fill",
                    label: "Voice Guidance",
                    helpText: "Reads prompts and encouragement aloud for users who prefer audio guidance.",
                    isEnabled: $voiceOn,
                    bigControlsOn: bigControlsOn
                )

                AccessibilityToggleRow(
                    symbol: "music.note",
                    label: "Sound Effects",
                    helpText: "Plays gentle tones for confirmations and exercise feedback.",
                    isEnabled: $soundsOn,
                    bigControlsOn: bigControlsOn
                )

                AccessibilityToggleRow(
                    symbol: "hand.tap.fill",
                    label: "Haptic Feedback",
                    helpText: "Adds light tap vibrations for tactile confirmation.",
                    isEnabled: $tapsOn,
                    bigControlsOn: bigControlsOn
                )

                quickTests

                Divider()

                Text("Display & Simplicity")
                    .font(.headline)
                    .foregroundStyle(.secondary)

                AccessibilityToggleRow(
                    symbol: "figure.walk.motion",
                    label: "Reduce Motion",
                    helpText: "Uses gentler transitions and less movement.",
                    isEnabled: $reduceMotionOn,
                    bigControlsOn: bigControlsOn
                )

                AccessibilityToggleRow(
                    symbol: "circle.lefthalf.filled",
                    label: "High Contrast Mode",
                    helpText: "Boosts contrast to improve readability.",
                    isEnabled: $highContrastOn,
                    bigControlsOn: bigControlsOn
                )

                AccessibilityToggleRow(
                    symbol: "moon.fill",
                    label: "Dark Mode",
                    helpText: "Use a darker appearance to reduce brightness and eye strain.",
                    isEnabled: $darkModeOn,
                    bigControlsOn: bigControlsOn
                )

                AccessibilityToggleRow(
                    symbol: "square.grid.2x2",
                    label: "Simplified UI",
                    helpText: "Uses a calmer layout with fewer distractions.",
                    isEnabled: $simpleModeOn,
                    bigControlsOn: bigControlsOn
                )

                languageAndSize
            }
        }
    }

    private var quickTests: some View {
        HStack(spacing: 12) {
            Button {
                let announcement = AppLocalizer.text("Voice guidance sample. Your settings are active.")
                audio.speak(announcement)
            } label: {
                Label("Test Voice", systemImage: "speaker.wave.2")
                    .font(bigControlsOn ? .body.bold() : .subheadline.bold())
                    .frame(maxWidth: .infinity, minHeight: buttonMinHeight)
                    .padding(.vertical, buttonYPadding)
                    .background(voiceOn ? theme.accentColor : Color.gray.opacity(0.35))
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!voiceOn)

            Button {
                haptics.successTap()
            } label: {
                Label("Test Haptic", systemImage: "hand.tap")
                    .font(bigControlsOn ? .body.bold() : .subheadline.bold())
                    .frame(maxWidth: .infinity, minHeight: buttonMinHeight)
                    .padding(.vertical, buttonYPadding)
                    .background(tapsOn ? Color.orange : Color.gray.opacity(0.35))
                    .foregroundStyle(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!tapsOn)
        }
    }

    private var languageAndSize: some View {
        Group {
            if sizeClass == .regular {
                HStack(alignment: .top, spacing: 12) {
                    sizeCard
                    langCard
                }
            } else {
                VStack(spacing: 12) {
                    sizeCard
                    langCard
                }
            }
        }
    }

    private var sizeCard: some View {
        makeInsetCard {
            VStack(alignment: .leading, spacing: 8) {
                Label("UI Size", systemImage: "textformat.size")
                    .font(.subheadline.bold())

                Picker("UI Size", selection: $uiScaleValue) {
                    ForEach(UIScaleMode.allCases) { mode in
                        Text(LocalizedStringKey(mode.shortTitle)).tag(mode.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                Text(LocalizedStringKey(uiScale.description))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var langCard: some View {
        makeInsetCard {
            VStack(alignment: .leading, spacing: 8) {
                Label("Language", systemImage: "globe")
                    .font(.subheadline.bold())

                Picker("Language", selection: $languageCode) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.displayName).tag(language.rawValue)
                    }
                }
                .pickerStyle(.menu)

                Text(AppLocalizer.format("Current language: %@", language.displayName))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var saveButtons: some View {
        VStack(spacing: 10) {
            Button {
                saveSetup()
            } label: {
                Text(canClose ? LocalizedStringKey("Save Settings") : LocalizedStringKey("Save and Continue"))
                    .font(bigControlsOn ? .title3.bold() : .headline)
                    .frame(maxWidth: .infinity, minHeight: buttonMinHeight)
                    .padding(bigControlsOn ? 20 : 16)
                    .background(theme.accentColor)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: .black.opacity(highContrastOn ? 0.03 : 0.16), radius: 10, y: 6)
            }
            .buttonStyle(.plain)

            Text(
                canClose
                    ? LocalizedStringKey("Changes apply immediately across the app.")
                    : LocalizedStringKey("You can reopen this anytime from Home.")
            )
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func makeSectionCard<Content: View>(cornerRadius: CGFloat = 24, @ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardColor)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(borderColor, lineWidth: borderWidth)
            }
            .shadow(color: .black.opacity(highContrastOn ? 0.03 : 0.08), radius: 12, y: 6)
    }

    @ViewBuilder
    private func makeInsetCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(innerCardColor)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(borderColor, lineWidth: borderWidth)
            }
    }

    private func saveSetup() {
        didFinishSetup = true
        haptics.successTap()
        let announcement = AppLocalizer.text("Setup saved. You're ready to begin.")
        audio.speak(announcement)

        if canClose {
            close()
        }
    }

    private func syncScale() {
        if uiScale == .normal, bigControlsOn {
            uiScaleValue = UIScaleMode.large.rawValue
        }

        let shouldEnableLegacyToggle = uiScale.usesExpandedLayout
        if bigControlsOn != shouldEnableLegacyToggle {
            bigControlsOn = shouldEnableLegacyToggle
        }
    }
}

private struct SetupStepCard: View {
    let stepNo: Int
    let symbol: String
    let headline: String
    let detailText: String

    @Environment(\.appTheme) private var theme
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastOn = false

    private var cardBg: Color {
        highContrastOn ? Color(.systemBackground) : theme.groupedBackground
    }

    private var borderColor: Color {
        highContrastOn ? Color.primary.opacity(0.7) : theme.separatorColor
    }

    private var borderWidth: CGFloat { highContrastOn ? 1.6 : 1 }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(theme.accentColor.opacity(0.14))
                    .frame(width: 42, height: 42)
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.accentColor)

                Text("\(stepNo)")
                    .font(.caption2.bold())
                    .foregroundStyle(.white)
                    .padding(4)
                    .background(theme.accentColor)
                    .clipShape(Circle())
                    .offset(x: 16, y: -16)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(AppLocalizer.text(headline))
                    .font(.subheadline.weight(.bold))
                Text(LocalizedStringKey(detailText))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(borderColor, lineWidth: borderWidth)
        }
    }
}

private struct AccessibilityToggleRow: View {
    let symbol: String
    let label: String
    let helpText: String
    @Binding var isEnabled: Bool
    let bigControlsOn: Bool

    @Environment(\.appTheme) private var theme
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastOn = false

    private var rowBg: Color {
        highContrastOn ? Color(.systemBackground) : theme.groupedBackground
    }

    private var borderColor: Color {
        highContrastOn ? Color.primary.opacity(0.7) : theme.separatorColor
    }

    private var borderWidth: CGFloat { highContrastOn ? 1.6 : 1 }

    var body: some View {
        Toggle(isOn: $isEnabled) {
            HStack(alignment: .top, spacing: bigControlsOn ? 14 : 12) {
                Image(systemName: symbol)
                    .font(bigControlsOn ? .title3.bold() : .body.bold())
                    .foregroundStyle(theme.accentColor)
                    .frame(width: bigControlsOn ? 28 : 24, height: bigControlsOn ? 28 : 24)

                VStack(alignment: .leading, spacing: 3) {
                    Text(LocalizedStringKey(label))
                        .font(bigControlsOn ? .body.bold() : .subheadline.bold())
                    Text(LocalizedStringKey(helpText))
                        .font(bigControlsOn ? .subheadline : .footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .controlSize(bigControlsOn ? .large : .regular)
        .tint(theme.accentColor)
        .padding(14)
        .background(rowBg)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(borderColor, lineWidth: borderWidth)
        }
    }
}

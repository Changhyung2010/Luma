import SwiftUI

struct ContentView: View {
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @EnvironmentObject var gameVM: GameViewModel
    @AppStorage(AppSettingsKeys.hasCompletedSetup) private var hasCompletedSetup = false
    @AppStorage(AppSettingsKeys.largerControlsEnabled) private var largerControlsEnabled = false
    @AppStorage(AppSettingsKeys.uiScaleMode) private var uiScaleModeRawValue = UIScaleMode.normal.rawValue
    @AppStorage(AppSettingsKeys.preferredLanguage) private var preferredLanguageCode = AppLanguage.english.rawValue
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var reduceMotionEnabled = false
    @AppStorage(AppSettingsKeys.darkModeEnabled) private var darkModeEnabled = false
    @AppStorage(AppSettingsKeys.simplifiedModeEnabled) private var simplifiedModeEnabled = false
    @State private var shouldShowWelcome = true
    @State private var isTransitioningSettings = false
    @State private var settingsTransitionTask: Task<Void, Never>?

    private var uiScaleMode: UIScaleMode {
        UIScaleMode(rawValue: uiScaleModeRawValue) ?? .normal
    }

    private var appLanguage: AppLanguage {
        AppLanguage(rawValue: preferredLanguageCode) ?? .english
    }

    private let appTheme = AppTheme.modern

    private var largeControlsActive: Bool {
        uiScaleMode != .normal
    }

    private var shouldReduceMotion: Bool {
        accessibilityReduceMotion || reduceMotionEnabled
    }

    var body: some View {
        ZStack {
            Group {
                if shouldShowWelcome {
                    LaunchWelcomeView {
                        handlePostWelcomeFlow()
                    }
                } else if hasCompletedSetup {
                    NavigationStack(path: $gameVM.navigationPath) {
                        HomeView()
                            .navigationDestination(for: AppRoute.self) { route in
                                switch route {
                                case .memory:
                                    MemoryGardenView()
                                case .focus:
                                    FocusFlowView()
                                case .language:
                                    WordBridgeView()
                                case .patternRecall:
                                    PatternRecallView()
                                case .signalSwitch:
                                    SignalSwitchView()
                                case .sentenceSense:
                                    SentenceSenseView()
                                case .glassFlow:
                                    GlassFlowView()
                                case .communication:
                                    CommunicationView()
                                case .results:
                                    ResultsView()
                                }
                            }
                    }
                } else {
                    SetupView(canClose: false)
                }
            }
            .modifier(GlobalAccessibilitySizingModifier(mode: uiScaleMode))
            .controlSize(largeControlsActive ? .large : .regular)
            .modifier(ClassicTypographyModifier())
            .preferredColorScheme(darkModeEnabled ? .dark : .light)
            .smoothColorSchemeTransition(isDarkMode: darkModeEnabled, reduceMotion: shouldReduceMotion)
            .environment(\.locale, Locale(identifier: appLanguage.localeIdentifier))
            .onAppear {
                synchronizeScaleSettings()
                synchronizeLanguageSetting()
            }
            .onValueChange(of: uiScaleModeRawValue) { _ in
                synchronizeScaleSettings()
                triggerSettingsTransition()
            }
            .onValueChange(of: preferredLanguageCode) { _ in
                synchronizeLanguageSetting()
                triggerSettingsTransition()
            }
            .onValueChange(of: simplifiedModeEnabled) { _ in
                triggerSettingsTransition()
            }

            if isTransitioningSettings && !shouldReduceMotion {
                SettingsChangeOverlay()
                    .transition(.asymmetric(
                        insertion: .opacity.animation(.easeOut(duration: 0.18)),
                        removal: .opacity.animation(.easeInOut(duration: 0.5))
                    ))
            }
        }
        .tint(appTheme.accentColor)
        .environment(\.appTheme, appTheme)
    }

    private func synchronizeScaleSettings() {
        migrateLegacyScaleSettingIfNeeded()
        synchronizeLegacyControlToggle()
    }

    private func migrateLegacyScaleSettingIfNeeded() {
        if uiScaleMode == .normal, largerControlsEnabled {
            uiScaleModeRawValue = UIScaleMode.large.rawValue
        }
    }

    private func synchronizeLegacyControlToggle() {
        let shouldEnableLegacyToggle = uiScaleMode.usesExpandedLayout
        if largerControlsEnabled != shouldEnableLegacyToggle {
            largerControlsEnabled = shouldEnableLegacyToggle
        }
    }

    private func synchronizeLanguageSetting() {
        if AppLanguage(rawValue: preferredLanguageCode) == nil {
            preferredLanguageCode = AppLanguage.english.rawValue
        }
    }

    private func handlePostWelcomeFlow() {
        shouldShowWelcome = false
    }

    private func triggerSettingsTransition() {
        guard !shouldReduceMotion else { return }
        settingsTransitionTask?.cancel()
        isTransitioningSettings = true
        settingsTransitionTask = Task {
            try? await Task.sleep(nanoseconds: 750_000_000)
            await MainActor.run {
                isTransitioningSettings = false
            }
        }
    }
}


private struct ClassicTypographyModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.1, *) {
            content.fontDesign(.serif)
        } else {
            content
        }
    }
}

private struct GlobalAccessibilitySizingModifier: ViewModifier {
    let mode: UIScaleMode

    @ViewBuilder
    func body(content: Content) -> some View {
        switch mode {
        case .normal:
            if UIDevice.current.userInterfaceIdiom == .pad {
                content.dynamicTypeSize(.xLarge)
            } else {
                content
            }
        case .large:
            content
                .dynamicTypeSize(.xxLarge)
                .environment(\.imageScale, .medium)
                .environment(\.defaultMinListRowHeight, 60)
                .environment(\.defaultMinListHeaderHeight, 44)
        case .extraLarge:
            content
                .dynamicTypeSize(.accessibility1)
                .environment(\.imageScale, .large)
                .environment(\.defaultMinListRowHeight, 68)
                .environment(\.defaultMinListHeaderHeight, 48)
        }
    }
}

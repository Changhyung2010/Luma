import SwiftUI

enum HomeMenuTab: String, CaseIterable, Hashable {
    case main
    case reflection
    case aac
    case history
    case settings

    var title: String {
        switch self {
        case .main:          return AppLocalizer.text("Home")
        case .reflection:    return AppLocalizer.text("Reflections")
        case .aac:           return "AAC"
        case .history:       return AppLocalizer.text("History")
        case .settings:      return AppLocalizer.text("Settings")
        }
    }

    var icon: String {
        switch self {
        case .main:          return "house.fill"
        case .reflection:    return "note.text"
        case .aac:           return "bubble.left.and.bubble.right.fill"
        case .history:       return "chart.line.uptrend.xyaxis"
        case .settings:      return "gearshape.fill"
        }
    }
}

struct HomeView: View {
    @EnvironmentObject var gameVM: GameViewModel
    @EnvironmentObject var audioManager: AudioManager
    @EnvironmentObject var hapticsManager: HapticsManager
    @EnvironmentObject var progressManager: ProgressManager
    @EnvironmentObject var reflectionStore: ReflectionStore
    @Environment(\.appTheme) private var appTheme
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var selectedTab: HomeMenuTab = .main
    @State private var showSettingsSheet = false
    @State private var splitColumnVisibility: NavigationSplitViewVisibility = .all
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false
    @AppStorage(AppSettingsKeys.largerControlsEnabled) private var largerControlsEnabled = false
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var reduceMotionEnabled = false
    @AppStorage(AppSettingsKeys.darkModeEnabled) private var darkModeEnabled = false
    @AppStorage(AppSettingsKeys.simplifiedModeEnabled) private var simplifiedModeEnabled = false
    @State private var reflectionDraft = ""

    private var primaryTabs: [HomeMenuTab] {
        simplifiedModeEnabled ? [.reflection, .aac, .history] : [.main, .reflection, .aac, .history]
    }

    private var defaultTab: HomeMenuTab {
        simplifiedModeEnabled ? .reflection : .main
    }

    private var cardColor: Color {
        highContrastEnabled ? Color(.systemBackground) : appTheme.secondaryGroupedBackground
    }

    private var borderColor: Color {
        highContrastEnabled ? Color.primary.opacity(0.7) : appTheme.separatorColor
    }

    private var borderWidth: CGFloat { highContrastEnabled ? 1.5 : 1 }
    private var shouldReduceMotion: Bool { accessibilityReduceMotion || reduceMotionEnabled }

    var body: some View {
        baseLayout
    }

    private var baseLayout: some View {
        Group {
            if usesSplitLayout {
                splitNavigationLayout
            } else {
                compactTabLayout
            }
        }
        .background(
            (highContrastEnabled ? Color(.systemBackground) : appTheme.groupedBackground)
                .ignoresSafeArea()
        )
        .tint(appTheme.accentColor)
        .onAppear {
            normalizeSelectedTab()
            synchronizeSplitColumnVisibility()
            let announcement = AppLocalizer.text("Welcome to Luma. Tap Start Daily Session to begin.")
            audioManager.speak(announcement)
        }
        .onValueChange(of: simplifiedModeEnabled) { _ in
            normalizeSelectedTab()
        }
        .onValueChange(of: gameVM.navigationPath) { _ in
            synchronizeSplitColumnVisibility()
        }
    }

    private var usesSplitLayout: Bool {
        horizontalSizeClass == .regular
    }

    private var compactTabLayout: some View {
        TabView(selection: $selectedTab) {
            if !simplifiedModeEnabled {
                // I hope the icons look okay in dark mode... 
                // definately need to check that later
                mainTabContent
                    .tag(HomeMenuTab.main)
                    .tabItem {
                        Label(HomeMenuTab.main.title, systemImage: HomeMenuTab.main.icon)
                    }
            }

            ReflectionTabView()
                .tag(HomeMenuTab.reflection)
                .tabItem {
                    Label(HomeMenuTab.reflection.title, systemImage: HomeMenuTab.reflection.icon)
                }

            CommunicationView()
                .tag(HomeMenuTab.aac)
                .tabItem {
                    Label(HomeMenuTab.aac.title, systemImage: HomeMenuTab.aac.icon)
                }

            HistoryView()
                .tag(HomeMenuTab.history)
                .tabItem {
                    Label(HomeMenuTab.history.title, systemImage: HomeMenuTab.history.icon)
                }
        }
        .overlay(alignment: .topTrailing) {
            settingsButton
                .padding(.top, 14)
                .padding(.trailing, 18)
        }
        .overlay(alignment: .bottom) {
            if simplifiedModeEnabled || selectedTab == .main {
                startSessionButton
                    .padding(.horizontal, 38)
                    .padding(.bottom, 70)
            }
        }
        .sheet(isPresented: $showSettingsSheet) {
            NavigationStack {
                SettingsTabView()
                    .navigationTitle(HomeMenuTab.settings.title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button {
                                showSettingsSheet = false
                            } label: {
                                Image(systemName: HomeMenuTab.settings.icon)
                            }
                            .accessibilityLabel(HomeMenuTab.settings.title)
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button(AppLocalizer.text("Done")) {
                                showSettingsSheet = false
                            }
                        }
                    }
            }
            .preferredColorScheme(darkModeEnabled ? .dark : .light)
            .smoothColorSchemeTransition(isDarkMode: darkModeEnabled, reduceMotion: shouldReduceMotion)
        }
        .navigationBarHidden(true)
    }

    private var splitNavigationLayout: some View {
        NavigationSplitView(columnVisibility: $splitColumnVisibility) {
            List {
                Section(AppLocalizer.text("Main")) {
                    ForEach(primaryTabs, id: \.self) { tab in
                        Button {
                            selectedTab = tab
                        } label: {
                            HStack {
                                Label(tab.title, systemImage: tab.icon)
                                Spacer()
                                if selectedTab == tab {
                                    Image(systemName: "checkmark")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(appTheme.accentColor)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("Luma")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        selectedTab = (selectedTab == .settings) ? defaultTab : .settings
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(selectedTab == .settings ? appTheme.accentColor : .secondary)
                    }
                    .accessibilityLabel(HomeMenuTab.settings.title)
                }
            }
        } detail: {
            selectedTabContent(for: selectedTab)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if simplifiedModeEnabled || selectedTab == .main {
                        splitBottomStartButton
                    }
                }
        }
        .navigationSplitViewStyle(.prominentDetail)
    }

    @ViewBuilder
    private func selectedTabContent(for tab: HomeMenuTab) -> some View {
        switch tab {
        case .main:
            mainTabContent
        case .reflection:
            ReflectionTabView()
        case .aac:
            CommunicationView()
        case .history:
            HistoryView()
        case .settings:
            SettingsTabView()
        }
    }

    private var settingsButton: some View {
        Button {
            showSettingsSheet.toggle()
        } label: {
            Image(systemName: HomeMenuTab.settings.icon)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(appTheme.accentColor)
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.16), radius: 8, x: 0, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(HomeMenuTab.settings.title)
        .accessibilityHint(AppLocalizer.text("Opens settings"))
    }

    private func normalizeSelectedTab() {
        if selectedTab == .settings || !primaryTabs.contains(selectedTab) {
            selectedTab = defaultTab
        }
    }

    private var appLogoHeader: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(appTheme.accentColor)
                    .frame(width: 44, height: 44)
                Circle()
                    .stroke(Color.white.opacity(0.35), lineWidth: 6)
                    .frame(width: 32, height: 32)
                Circle()
                    .fill(Color.white.opacity(0.9))
                    .frame(width: 14, height: 14)
            }
            .frame(width: 44, height: 44)
            .shadow(color: appTheme.accentColor.opacity(0.35), radius: 6, x: 0, y: 3)

            VStack(alignment: .leading, spacing: 2) {
                Text("Luma")
                    .font(.title3.bold())
                    .foregroundStyle(.primary)
                Text("Cognitive wellness")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .padding(.bottom, 4)
    }

    private var mainTabContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if !simplifiedModeEnabled {
                    appLogoHeader

                    // Gentle Daily Goal
                    DailyGoalCard()

                    StreakCardView()

                    DailyReflectionCard(
                        reflection: $reflectionDraft,
                        isSimplified: simplifiedModeEnabled,
                        accentColor: appTheme.accentColor,
                        onSave: {
                            let trimmed = reflectionDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            reflectionStore.save(text: trimmed)
                            if !trimmed.isEmpty {
                                audioManager.speak(AppLocalizer.text("Reflection saved"))
                            }
                        }
                    )
                    GameCard(
                        title: "AAC Board",
                        icon: "bubble.left.and.bubble.right.fill",
                        description: "Free, offline board for expressing needs, emotions, and requests with dignity."
                    ) {
                        hapticsManager.lightTap()
                        gameVM.navigate(to: .communication)
                    }

                    #if targetEnvironment(simulator)
                    Text("Running in Simulator - full experience available on device")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                    #endif
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 36)
            .centeredContentWidth()
        }
        .onAppear {
            reflectionDraft = reflectionStore.todayText()
        }
    }

    private var startSessionButton: some View {
        Button {
            hapticsManager.lightTap()
            if usesSplitLayout {
                splitColumnVisibility = .detailOnly
            }
            gameVM.startSessionFlow(using: progressManager)
        } label: {
            Text("Start Daily Session")
                .font(.headline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: largerControlsEnabled ? 68 : 52)
                .padding(.horizontal, largerControlsEnabled ? 26 : 20)
                .foregroundStyle(.white)
                .background(appTheme.accentColor)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Start Daily Session")
        .accessibilityHint("Starts a daily cognitive wellness session")
    }

    private var splitBottomStartButton: some View {
        HStack {
            Spacer(minLength: 0)
            startSessionButton
                .frame(maxWidth: 560)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 14)
        .background(Color.clear)
    }

    private func synchronizeSplitColumnVisibility() {
        guard usesSplitLayout else { return }
        splitColumnVisibility = gameVM.navigationPath.isEmpty ? .all : .detailOnly
    }
}

private struct DailyGoalCard: View {
    @EnvironmentObject var progressManager: ProgressManager
    @Environment(\.appTheme) private var appTheme
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false
    
    private var cardColor: Color {
        highContrastEnabled ? Color(.systemBackground) : appTheme.secondaryGroupedBackground
    }

    private var borderColor: Color {
        highContrastEnabled ? Color.primary.opacity(0.7) : appTheme.separatorColor
    }
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: progressManager.todaySessionCount > 0 ? "checkmark.circle.fill" : "circle")
                .font(.title)
                .foregroundStyle(appTheme.accentColor)
            
            VStack(alignment: .leading, spacing: 4) {
                Text("Daily Goal")
                    .font(.headline)
                Text(progressManager.todaySessionCount > 0 ? "Session complete. Great work!" : "Complete today's session")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(18)
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(borderColor, lineWidth: 1)
        }
    }
}

struct StreakCardView: View {
    @Environment(\.appTheme) private var appTheme
    @EnvironmentObject private var progressManager: ProgressManager
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false

    private var cardColor: Color {
        highContrastEnabled ? Color(.systemBackground) : appTheme.secondaryGroupedBackground
    }

    private var borderColor: Color {
        highContrastEnabled ? Color.primary.opacity(0.7) : appTheme.separatorColor
    }

    private var borderWidth: CGFloat { highContrastEnabled ? 1.5 : 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Daily Streak")
                .font(.headline)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(progressManager.currentStreak)")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                Text("days")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Text("A short daily routine helps keep your momentum steady.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(borderColor, lineWidth: borderWidth)
        }
    }
}

struct SettingsTabView: View {
    @EnvironmentObject var audioManager: AudioManager
    @EnvironmentObject var hapticsManager: HapticsManager
    @Environment(\.appTheme) private var appTheme
    @AppStorage(AppSettingsKeys.voiceGuidanceEnabled) private var voiceGuidanceEnabled = true
    @AppStorage(AppSettingsKeys.soundEffectsEnabled) private var soundEffectsEnabled = true
    @AppStorage(AppSettingsKeys.hapticsEnabled) private var hapticsEnabled = true
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var reduceMotionEnabled = false
    @AppStorage(AppSettingsKeys.largerControlsEnabled) private var largerControlsEnabled = false
    @AppStorage(AppSettingsKeys.uiScaleMode) private var uiScaleModeRawValue = UIScaleMode.normal.rawValue
    @AppStorage(AppSettingsKeys.preferredLanguage) private var preferredLanguageCode = AppLanguage.english.rawValue
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false
    @AppStorage(AppSettingsKeys.darkModeEnabled) private var darkModeEnabled = false
    @AppStorage(AppSettingsKeys.simplifiedModeEnabled) private var simplifiedModeEnabled = false
    private let credits: [String] = [
        "Built on Mac",
        "Prototyped and Designed on Figma",
        "Coded on Xcode",
        "Developed by Changhyung Lee"
    ]
    private let accessibilityInsights: [AccessibilityInsight] = [
        AccessibilityInsight(
            title: "Voice Guidance",
            detail: "Speech lets the app talk through each exercise for those who struggle with reading."
        ),
        AccessibilityInsight(
            title: "Reduce Motion",
            detail: "Turning on Reduce Motion keeps transitions calm for users sensitive to animation."
        ),
        AccessibilityInsight(
            title: "Simplified UI",
            detail: "Simplified layouts remove clutter so memory cues and exercises stay front and center."
        )
    ]

    private var cardColor: Color {
        highContrastEnabled ? Color(.systemBackground) : appTheme.secondaryGroupedBackground
    }

    private var borderColor: Color {
        highContrastEnabled ? Color.primary.opacity(0.7) : appTheme.separatorColor
    }

    private var borderWidth: CGFloat { highContrastEnabled ? 1.5 : 1 }
    private var uiScaleMode: UIScaleMode { UIScaleMode(rawValue: uiScaleModeRawValue) ?? .normal }
    private var preferredLanguage: AppLanguage { AppLanguage(rawValue: preferredLanguageCode) ?? .english }
    private var controlVerticalPadding: CGFloat { largerControlsEnabled ? 16 : 12 }
    private var controlMinHeight: CGFloat { largerControlsEnabled ? 56 : 44 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Settings")
                        .font(.largeTitle.bold())
                    Text("Accessibility preferences")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 12) {
                    SettingsToggleRow(icon: "speaker.wave.2.fill", title: "Voice Guidance", isOn: $voiceGuidanceEnabled, largerControlsEnabled: largerControlsEnabled, accentColor: appTheme.accentColor)
                    SettingsToggleRow(icon: "music.note", title: "Sound Effects", isOn: $soundEffectsEnabled, largerControlsEnabled: largerControlsEnabled, accentColor: appTheme.accentColor)
                    SettingsToggleRow(icon: "hand.tap.fill", title: "Haptic Feedback", isOn: $hapticsEnabled, largerControlsEnabled: largerControlsEnabled, accentColor: appTheme.accentColor)
                    SettingsToggleRow(icon: "figure.walk.motion", title: "Reduce Motion", isOn: $reduceMotionEnabled, largerControlsEnabled: largerControlsEnabled, accentColor: appTheme.accentColor)
                    SettingsToggleRow(icon: "circle.lefthalf.filled", title: "High Contrast Mode", isOn: $highContrastEnabled, largerControlsEnabled: largerControlsEnabled, accentColor: appTheme.accentColor)
                    SettingsToggleRow(icon: "moon.fill", title: "Dark Mode", isOn: $darkModeEnabled, largerControlsEnabled: largerControlsEnabled, accentColor: appTheme.accentColor)
                    SettingsToggleRow(icon: "square.grid.2x2", title: "Simplified UI", isOn: $simplifiedModeEnabled, largerControlsEnabled: largerControlsEnabled, accentColor: appTheme.accentColor)
                }
                .padding(18)
                .background(cardColor)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(borderColor, lineWidth: borderWidth)
                }

                insightSection

                uiSizeCard

                HStack(spacing: 12) {
                    Button {
                        let announcement = AppLocalizer.text("Voice guidance sample. Your settings are active.")
                        audioManager.speak(announcement)
                    } label: {
                        Label("Test Voice", systemImage: "speaker.wave.2")
                            .font(largerControlsEnabled ? .body.bold() : .subheadline.bold())
                            .frame(maxWidth: .infinity, minHeight: controlMinHeight)
                            .padding(.vertical, controlVerticalPadding)
                            .background(voiceGuidanceEnabled ? appTheme.accentColor : Color.gray.opacity(0.4))
                            .foregroundColor(.black)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!voiceGuidanceEnabled)

                    Button {
                        hapticsManager.successTap()
                    } label: {
                        Label("Test Haptic", systemImage: "hand.tap")
                            .font(largerControlsEnabled ? .body.bold() : .subheadline.bold())
                            .frame(maxWidth: .infinity, minHeight: controlMinHeight)
                            .padding(.vertical, controlVerticalPadding)
                            .background(hapticsEnabled ? Color.orange : Color.gray.opacity(0.4))
                            .foregroundColor(.black)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!hapticsEnabled)
                }

                Text("Changes are saved automatically and apply across the app.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                creditsCard

                if highContrastEnabled {
                    Text("High contrast mode is currently ON")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.yellow.opacity(0.25))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 36)
            .centeredContentWidth()
        }
        .onAppear {
            synchronizeScaleSettings()
        }
        .onValueChange(of: uiScaleModeRawValue) { _ in
            synchronizeScaleSettings()
        }
    }

    private var uiSizeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("UI Size", systemImage: "textformat.size")
                .font(.headline)
                .foregroundStyle(.primary)

            Picker("UI Size", selection: $uiScaleModeRawValue) {
                ForEach(UIScaleMode.allCases) { mode in
                    Text(LocalizedStringKey(mode.shortTitle)).tag(mode.rawValue)
                }
            }
            .pickerStyle(.segmented)

            Text(LocalizedStringKey(uiScaleMode.description))
                .font(.footnote)
                .foregroundStyle(.secondary)

            Divider()
                .padding(.vertical, 2)

            Label("Language", systemImage: "globe")
                .font(.headline)
                .foregroundStyle(.primary)

            Picker("Language", selection: $preferredLanguageCode) {
                ForEach(AppLanguage.allCases) { language in
                    Text(language.displayName).tag(language.rawValue)
                }
            }
            .pickerStyle(.menu)

            Text(AppLocalizer.format("Current language: %@", preferredLanguage.displayName))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(borderColor, lineWidth: borderWidth)
        }
    }

    private var insightSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Accessibility Insights")
                .font(.headline)
                .foregroundStyle(.secondary)

            ForEach(accessibilityInsights) { insight in
                Button {
                    audioManager.speak(insight.detail)
                } label: {
                    HStack {
                        Image(systemName: "info.circle")
                            .foregroundStyle(appTheme.accentColor)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(insight.title)
                                .font(.subheadline.weight(.semibold))
                            Text(insight.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                    }
                    .padding(12)
                    .background(cardColor)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(borderColor, lineWidth: borderWidth)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 12)
    }

    private func synchronizeScaleSettings() {
        if uiScaleMode == .normal, largerControlsEnabled {
            uiScaleModeRawValue = UIScaleMode.large.rawValue
        }

        let shouldEnableLegacyToggle = uiScaleMode.usesExpandedLayout
        if largerControlsEnabled != shouldEnableLegacyToggle {
            largerControlsEnabled = shouldEnableLegacyToggle
        }
    }

    private var creditsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Credits", systemImage: "rosette")
                .font(.headline)
                .foregroundStyle(appTheme.accentColor)

            ForEach(credits, id: \.self) { credit in
                HStack(alignment: .top, spacing: 8) {
                    Text("•")
                        .foregroundStyle(appTheme.accentColor)
                        .font(.subheadline.bold())
                    Text(LocalizedStringKey(credit))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(borderColor, lineWidth: borderWidth)
        }
    }
}

private struct SettingsToggleRow: View {
    let icon: String
    let title: String
    @Binding var isOn: Bool
    let largerControlsEnabled: Bool
    let accentColor: Color

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: largerControlsEnabled ? 12 : 10) {
                Image(systemName: icon)
                    .foregroundStyle(accentColor)
                    .frame(width: largerControlsEnabled ? 26 : 22, height: largerControlsEnabled ? 26 : 22)
                Text(LocalizedStringKey(title))
                    .font(largerControlsEnabled ? .body.weight(.semibold) : .subheadline.weight(.semibold))
            }
        }
        .controlSize(largerControlsEnabled ? .large : .regular)
        .frame(minHeight: largerControlsEnabled ? 52 : 44)
        .tint(accentColor)
    }
}

private struct AccessibilityInsight: Identifiable {
    let id = UUID()
    let title: String
    let detail: String
}

struct GameCard: View {
    let title: String
    let icon: String
    let description: String
    let action: () -> Void
    @Environment(\.appTheme) private var appTheme
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false

    private var cardColor: Color {
        highContrastEnabled ? Color(.systemBackground) : appTheme.secondaryGroupedBackground
    }

    private var borderColor: Color {
        highContrastEnabled ? Color.primary.opacity(0.7) : appTheme.separatorColor
    }

    private var borderWidth: CGFloat { highContrastEnabled ? 1.5 : 1 }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(appTheme.accentColor)
                    .frame(width: 44, height: 44)
                    .background(appTheme.accentColor.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(LocalizedStringKey(title))
                        .font(.headline)
                    Text(LocalizedStringKey(description))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardColor)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(borderColor, lineWidth: borderWidth)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            AppLocalizer.format(
                "%@, %@",
                AppLocalizer.text(title),
                AppLocalizer.text(description)
            )
        )
    }
}

private struct DailyReflectionCard: View {
    @EnvironmentObject private var hapticsManager: HapticsManager
    let reflection: Binding<String>
    let isSimplified: Bool
    let accentColor: Color
    let onSave: () -> Void
    @State private var showSavedMessage = false

    private var hasReflectionText: Bool {
        !reflection.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Daily Reflection")
                    .font(.headline)
                Spacer()
                if isSimplified {
                    Text("One line")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Text("Jot down how you feel; even small insights keep mood and cognition connected.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            ScribbleTextEditor(text: reflection)
                .frame(minHeight: 100)
                .padding(12)
                .background(Color(.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color(.separator).opacity(0.7), lineWidth: 1)
                }

            Button {
                hapticsManager.lightTap()
                onSave()
                guard hasReflectionText else { return }
                withAnimation(.easeInOut(duration: 0.2)) {
                    showSavedMessage = true
                }
            } label: {
                Text("Save Reflection")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(accentColor)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            if showSavedMessage {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(accentColor)
                    Text("Reflection saved")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .transition(.opacity)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: Color.black.opacity(0.06), radius: 6, y: 2)
        .onValueChange(of: reflection.wrappedValue) { _ in
            guard showSavedMessage else { return }
            withAnimation(.easeInOut(duration: 0.2)) {
                showSavedMessage = false
            }
        }
    }
}

import SwiftUI

private struct FocusStimulus: Equatable {
    let symbol: String
    let label: String
}

private struct AttentionTrial: Identifiable {
    let id = UUID()
    let stimulus: FocusStimulus
    let isGoTrial: Bool
}

struct FocusFlowView: View {
    @EnvironmentObject var gameVM: GameViewModel
    @EnvironmentObject var progressManager: ProgressManager
    @EnvironmentObject var audioManager: AudioManager
    @EnvironmentObject var hapticsManager: HapticsManager
    @Environment(\.appTheme) private var appTheme
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var reduceMotionEnabled = false
    @AppStorage(AppSettingsKeys.adaptiveTimeWindowBonusSeconds) private var adaptiveTimeBonusSeconds = 0

    @State private var gameStarted = false
    @State private var isComplete = false
    @State private var trials: [AttentionTrial] = []
    @State private var currentTrialIndex = 0
    @State private var correctResponses = 0
    @State private var trialTimeRemaining = 5
    @State private var trialTimer: Timer?
    @State private var isAdvancingToLanguage = false
    @State private var targetStimulus = FocusStimulus(symbol: "⭐️", label: "Star")
    @State private var showExitConfirmation = false
    @State private var trialStartedAt = Date()
    @State private var responseLatencies: [TimeInterval] = []
    @State private var trialResults: [Bool] = []

    private let allStimuli: [FocusStimulus] = [
        FocusStimulus(symbol: "⭐️", label: "Star"),
        FocusStimulus(symbol: "🍎", label: "Apple"),
        FocusStimulus(symbol: "🚗", label: "Car"),
        FocusStimulus(symbol: "🔔", label: "Bell"),
        FocusStimulus(symbol: "🌙", label: "Moon"),
        FocusStimulus(symbol: "🎵", label: "Music"),
        FocusStimulus(symbol: "🧩", label: "Puzzle"),
        FocusStimulus(symbol: "🍀", label: "Clover")
    ]

    private var shouldReduceMotion: Bool {
        reduceMotion || reduceMotionEnabled
    }

    private var usesRegularLayout: Bool {
        horizontalSizeClass == .regular
    }

    private var contentMaxWidth: CGFloat {
        usesRegularLayout ? 1160 : .infinity
    }

    private var contentHorizontalPadding: CGFloat {
        usesRegularLayout ? 28 : AppLayoutMetrics.horizontalPadding
    }

    private var stimulusMinHeight: CGFloat {
        usesRegularLayout ? 340 : 280
    }

    private var difficultyTier: DifficultyTier {
        progressManager.difficultyProfile.focus
    }

    private var trialsCount: Int {
        switch difficultyTier {
        case .gentle:
            return 10
        case .steady:
            return 14
        case .challenge:
            return 18
        }
    }

    private var responseWindowSeconds: Int {
        let baselineWindow: Int
        switch difficultyTier {
        case .gentle:
            baselineWindow = 6
        case .steady:
            baselineWindow = 5
        case .challenge:
            baselineWindow = 4
        }
        let adaptedWindow = baselineWindow + max(adaptiveTimeBonusSeconds, 0)
        return min(max(adaptedWindow, 3), 9)
    }

    private var goTrialRatio: Double {
        switch difficultyTier {
        case .gentle:
            return 0.60
        case .steady:
            return 0.50
        case .challenge:
            return 0.45
        }
    }

    private var currentTrial: AttentionTrial? {
        guard trials.indices.contains(currentTrialIndex) else { return nil }
        return trials[currentTrialIndex]
    }

    var body: some View {
        ZStack {
            appTheme.groupedBackground
                .ignoresSafeArea()

            AdaptiveScreenScroll(
                maxContentWidth: contentMaxWidth,
                horizontalPadding: contentHorizontalPadding
            ) {
                VStack {
                    if !gameStarted {
                        instructionView
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .opacity
                                )
                            )
                    } else if !isComplete {
                        gameView
                            .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    } else {
                        resultsView
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: .leading).combined(with: .opacity),
                                    removal: .opacity
                                )
                            )
                    }
                }
                .animation(shouldReduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.88), value: gameStarted)
                .animation(shouldReduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.88), value: isComplete)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Exit") {
                    showExitConfirmation = true
                }
            }
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .alert("Exit Session?", isPresented: $showExitConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Exit to Home", role: .destructive) {
                gameVM.returnToHome()
            }
        } message: {
            Text("Your current task progress will be lost.")
        }
        .onAppear {
            prepareTargetStimulus()
            let announcement = AppLocalizer.text("This is an inhibitory control exercise using a Go and NoGo format.")
            audioManager.speak(announcement)
        }
        .onDisappear {
            trialTimer?.invalidate()
            trialTimer = nil
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomPrimaryActionBar
        }
    }

    private var instructionView: some View {
        VStack(spacing: 22) {
            Label("Inhibitory Control Task", systemImage: "scope")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(appTheme.accentColor)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(appTheme.accentColor.opacity(0.12))
                .clipShape(Capsule())

            Text("Inhibitory Control Task")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)

            Text(AppLocalizer.format("Personalized difficulty: %@", difficultyTier.title))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Text(targetStimulus.symbol)
                        .font(.system(size: 52))
                        .frame(width: 66, height: 66)
                        .background(appTheme.accentColor.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Target symbol")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(LocalizedStringKey(targetStimulus.label))
                            .font(.title3.weight(.semibold))
                    }
                    Spacer()
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Label("Tap GO when the target symbol appears", systemImage: "checkmark.circle")
                    Label("Tap HOLD for every other symbol", systemImage: "pause.circle")
                }
                .font(.subheadline)
            }
            .seniorFriendlyCard(cornerRadius: 20)

            Text("This attention and inhibition format is based on Go/NoGo cognitive training.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var gameView: some View {
        VStack(spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(
                        AppLocalizer.format(
                            "Trial %d/%d",
                            min(currentTrialIndex + 1, trialsCount),
                            trialsCount
                        )
                    )
                        .font(.title3.weight(.semibold))
                    Text(AppLocalizer.format("Time: %ds", trialTimeRemaining))
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Skip") {
                    completeExercise()
                }
                .foregroundColor(.secondary)
            }
            .padding(.horizontal, 4)

            Text("GO for target. HOLD for all others.")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 10)
                .background(appTheme.secondaryGroupedBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(appTheme.separatorColor, lineWidth: 1)
                )

            if let trial = currentTrial {
                VStack(spacing: 12) {
                    Text(trial.stimulus.symbol)
                        .font(.system(size: 92))

                    Text(LocalizedStringKey(trial.stimulus.label))
                        .font(.title2.bold())
                }
                .frame(maxWidth: .infinity, minHeight: stimulusMinHeight)
                .background(appTheme.secondaryGroupedBackground)
                .clipShape(RoundedRectangle(cornerRadius: 32))
                .overlay(
                    RoundedRectangle(cornerRadius: 32)
                        .stroke(Color(.separator).opacity(0.35), lineWidth: 1)
                )
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Current symbol")
                .accessibilityValue(AppLocalizer.text(trial.stimulus.label))
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var resultsView: some View {
        VStack(spacing: 32) {
            Text("Inhibitory Control Task Complete")
                .font(.largeTitle.bold())

            VStack(spacing: 8) {
                Text(AppLocalizer.format("You answered %d out of %d correctly", correctResponses, trials.count))
                    .font(.title2)
                Text("Your response control is improving.")
                    .font(.body)
                    .foregroundColor(.secondary)
            }

        }
        .frame(maxWidth: .infinity)
        .onAppear {
            audioManager.playEncouragementSound()
        }
    }

    private var attentionScore: Double {
        guard !trials.isEmpty else { return 0 }
        return Double(correctResponses) / Double(trials.count)
    }

    @ViewBuilder
    private var bottomPrimaryActionBar: some View {
        if !gameStarted {
            bottomActionContainer {
                Button {
                    withAnimation(shouldReduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.88)) {
                        gameStarted = true
                    }
                    startExercise()
                } label: {
                    Text("Start Inhibitory Task")
                        .seniorPrimaryActionButton()
                }
                .buttonStyle(.plain)
            }
        } else if isComplete {
            bottomActionContainer {
                Button {
                    guard !isAdvancingToLanguage else { return }
                    isAdvancingToLanguage = true
                    withAnimation(shouldReduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85)) {
                        gameVM.completeFocusGame(
                            score: min(attentionScore, 1.0),
                            responseLatencies: responseLatencies,
                            trialResults: trialResults
                        )
                        gameVM.advanceAfterCompleting(route: .focus)
                    }
                } label: {
                    HStack {
                        Text("Next Task")
                        Image(systemName: "arrow.right")
                    }
                    .seniorPrimaryActionButton()
                }
                .buttonStyle(.plain)
                .disabled(isAdvancingToLanguage)
            }
        } else if currentTrial != nil {
            bottomActionContainer {
                HStack(spacing: 14) {
                    Button {
                        submitResponse(goSelected: true)
                    } label: {
                        Text("GO")
                            .seniorPrimaryActionButton(background: .forestGreen)
                    }
                    .buttonStyle(.plain)

                    Button {
                        submitResponse(goSelected: false)
                    } label: {
                        Text("HOLD")
                            .seniorPrimaryActionButton()
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func bottomActionContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack {
            Spacer(minLength: 0)
            content()
                .frame(maxWidth: 560)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    private func prepareTargetStimulus() {
        targetStimulus = allStimuli.randomElement() ?? FocusStimulus(symbol: "⭐️", label: "Star")
    }

    private func startExercise() {
        // generating trials... hope it doesnt crash lol
        prepareTargetStimulus()
        correctResponses = 0
        currentTrialIndex = 0
        isComplete = false
        isAdvancingToLanguage = false
        responseLatencies.removeAll()
        trialResults.removeAll()

        let goCount = max(1, Int((Double(trialsCount) * goTrialRatio).rounded()))
        let noGoCount = max(0, trialsCount - goCount)

        let goTrials: [AttentionTrial] = (0..<goCount).map { _ in
            AttentionTrial(stimulus: targetStimulus, isGoTrial: true)
        }

        let distractorPool = allStimuli.filter { $0 != targetStimulus }
        let noGoTrials: [AttentionTrial] = (0..<noGoCount).map { _ in
            let stimulus = distractorPool.randomElement() ?? FocusStimulus(symbol: "🍎", label: "Apple")
            return AttentionTrial(stimulus: stimulus, isGoTrial: false)
        }

        trials = (goTrials + noGoTrials).shuffled()
        startTrialTimer()

        let announcement = AppLocalizer.format(
            "Remember: GO on %@. HOLD on everything else.",
            AppLocalizer.text(targetStimulus.label)
        )
        audioManager.speak(announcement)
    }

    private func startTrialTimer() {
        trialTimer?.invalidate()
        trialTimeRemaining = responseWindowSeconds
        trialStartedAt = Date()

        trialTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { timer in
            if trialTimeRemaining > 1 {
                trialTimeRemaining -= 1
            } else {
                timer.invalidate()
                trialTimer = nil
                submitResponse(goSelected: nil)
            }
        }
    }

    private func submitResponse(goSelected: Bool?) {
        guard !isComplete, trials.indices.contains(currentTrialIndex) else { return }

        let latency = max(Date().timeIntervalSince(trialStartedAt), 0)
        responseLatencies.append(latency)

        let trial = trials[currentTrialIndex]
        let isCorrect: Bool
        if let goSelected {
            isCorrect = goSelected == trial.isGoTrial
        } else {
            isCorrect = false
        }

        trialResults.append(isCorrect)

        if isCorrect {
            correctResponses += 1
            hapticsManager.successTap()
            audioManager.playCorrectSound()
        } else {
            hapticsManager.errorTap()
        }

        advanceTrial()
    }

    private func advanceTrial() {
        trialTimer?.invalidate()
        trialTimer = nil

        if currentTrialIndex < trials.count - 1 {
            withAnimation(shouldReduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85)) {
                currentTrialIndex += 1
            }
            startTrialTimer()
        } else {
            completeExercise()
        }
    }

    private func completeExercise() {
        trialTimer?.invalidate()
        trialTimer = nil
        withAnimation(shouldReduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85)) {
            isComplete = true
        }
    }
}

import SwiftUI

private struct SignalColorOption: Identifiable, Equatable {
    let name: String
    let color: Color

    var id: String { name }
}

private struct SignalTrial: Identifiable {
    let id = UUID()
    let displayedWord: String
    let inkColorName: String
    let inkColor: Color
    let isCongruent: Bool
}

struct SignalSwitchView: View {
    @EnvironmentObject var gameVM: GameViewModel
    @EnvironmentObject var progressManager: ProgressManager
    @EnvironmentObject var audioManager: AudioManager
    @EnvironmentObject var hapticsManager: HapticsManager
    @Environment(\.appTheme) private var appTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var reduceMotionEnabled = false

    @State private var gameStarted = false
    @State private var isComplete = false
    @State private var trials: [SignalTrial] = []
    @State private var currentIndex = 0
    @State private var correctCount = 0
    @State private var isAdvancingToNext = false
    @State private var showExitConfirmation = false
    @State private var trialStartedAt = Date()
    @State private var responseLatencies: [TimeInterval] = []
    @State private var preSwitchLatencies: [TimeInterval] = []
    @State private var postSwitchLatencies: [TimeInterval] = []
    @State private var congruentLatencies: [TimeInterval] = []
    @State private var incongruentLatencies: [TimeInterval] = []
    @State private var trialResults: [Bool] = []
    @State private var didAnnounceRuleSwitch = false
    @State private var measuredContentWidth: CGFloat = 0

    private let colorOptions: [SignalColorOption] = [
        SignalColorOption(name: "Red", color: .red),
        SignalColorOption(name: "Blue", color: .blue),
        SignalColorOption(name: "Green", color: .forestGreen),
        SignalColorOption(name: "Orange", color: .orange)
    ]

    private var shouldReduceMotion: Bool {
        reduceMotion || reduceMotionEnabled
    }

    private var usesRegularLayout: Bool {
        horizontalSizeClass == .regular
    }

    private var contentMaxWidth: CGFloat {
        usesRegularLayout ? 1120 : .infinity
    }

    private var contentHorizontalPadding: CGFloat {
        usesRegularLayout ? 28 : AppLayoutMetrics.horizontalPadding
    }

    private var layoutContentWidth: CGFloat {
        if measuredContentWidth > 0 {
            return measuredContentWidth
        }
        return contentMaxWidth.isFinite ? contentMaxWidth : 390
    }

    private var trialCardMinHeight: CGFloat {
        let ratio = usesRegularLayout ? 0.28 : 0.62
        return ActivityCardSizing.clamp(layoutContentWidth * ratio, lowerBound: 220, upperBound: 360)
    }

    private var responseOptionMinHeight: CGFloat {
        let optionWidth = ActivityCardSizing.columnWidth(
            contentWidth: layoutContentWidth,
            columns: 2,
            spacing: 12
        )
        return ActivityCardSizing.clamp(optionWidth * 0.45, lowerBound: 70, upperBound: 150)
    }

    private var difficultyTier: DifficultyTier {
        progressManager.difficultyProfile.focus
    }

    private var trialCount: Int {
        switch difficultyTier {
        case .gentle:
            return 10
        case .steady:
            return 14
        case .challenge:
            return 18
        }
    }

    private var congruentChance: Double {
        switch difficultyTier {
        case .gentle:
            return 0.45
        case .steady:
            return 0.35
        case .challenge:
            return 0.25
        }
    }

    private var currentTrial: SignalTrial? {
        guard trials.indices.contains(currentIndex) else { return nil }
        return trials[currentIndex]
    }

    private var ruleSwitchIndex: Int {
        max(1, trialCount / 2)
    }

    private var isRuleSwitched: Bool {
        currentIndex >= ruleSwitchIndex
    }

    private var activeRuleText: String {
        if isRuleSwitched {
            return "Rule B: Ignore ink color. Choose the word meaning."
        }
        return "Rule A: Ignore word meaning. Choose the ink color."
    }

    private var switchCost: TimeInterval? {
        let ruleSwitchCost: TimeInterval? = {
            guard !preSwitchLatencies.isEmpty, !postSwitchLatencies.isEmpty else { return nil }
            let preWindow = Array(preSwitchLatencies.suffix(3))
            let postWindow = Array(postSwitchLatencies.prefix(3))
            guard !preWindow.isEmpty, !postWindow.isEmpty else { return nil }
            let preAvg = preWindow.reduce(0, +) / Double(preWindow.count)
            let postAvg = postWindow.reduce(0, +) / Double(postWindow.count)
            return max(postAvg - preAvg, 0)
        }()

        let interferenceCost: TimeInterval? = {
            guard !congruentLatencies.isEmpty, !incongruentLatencies.isEmpty else { return nil }
            let congruentAvg = congruentLatencies.reduce(0, +) / Double(congruentLatencies.count)
            let incongruentAvg = incongruentLatencies.reduce(0, +) / Double(incongruentLatencies.count)
            return max(incongruentAvg - congruentAvg, 0)
        }()

        switch (ruleSwitchCost, interferenceCost) {
        case let (.some(rule), .some(interference)):
            return (rule + interference) / 2
        case let (.some(rule), nil):
            return rule
        case let (nil, .some(interference)):
            return interference
        case (nil, nil):
            return nil
        }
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
                    } else if !isComplete {
                        activeTrialView
                    } else {
                        resultsView
                    }
                }
                .background(contentWidthProbe)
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
            let announcement = AppLocalizer.text("Cognitive flexibility task based on Stroop interference and rule switching.")
            audioManager.speak(announcement)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomPrimaryActionBar
        }
    }

    private var instructionView: some View {
        VStack(spacing: 22) {
            Label("Cognitive Flexibility Task", systemImage: "paintpalette.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(appTheme.accentColor)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(appTheme.accentColor.opacity(0.12))
                .clipShape(Capsule())

            Text("Rule Switching (Stroop Variant)")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)

            Text(AppLocalizer.format("Personalized difficulty: %@", difficultyTier.title))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 12) {
                VStack(spacing: 4) {
                    Text("BLUE")
                        .font(.system(size: 44, weight: .heavy, design: .rounded))
                        .foregroundStyle(.red)
                    Text("Correct answer: Red")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Label("Ignore the word meaning", systemImage: "eye.slash")
                    Label("Choose the ink color only", systemImage: "hand.tap")
                }
                .font(.subheadline)
            }
            .seniorFriendlyCard(cornerRadius: 20)

            Text("This is based on the Stroop attention-control paradigm.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var activeTrialView: some View {
        VStack(spacing: 22) {
            HStack {
                Text(AppLocalizer.format("Trial %d/%d", min(currentIndex + 1, trialCount), trialCount))
                    .font(.title3.weight(.semibold))
                Spacer()
            }
            .padding(.horizontal, 4)

            Text(activeRuleText)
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
                    Text("Which color is this word?")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Text(AppLocalizer.text(trial.displayedWord).uppercased())
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                        .foregroundStyle(trial.inkColor)
                        .padding(.vertical, 8)
                }
                .frame(maxWidth: .infinity, minHeight: trialCardMinHeight)
                .background(appTheme.secondaryGroupedBackground)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(Color(.separator).opacity(0.28), lineWidth: 1)
                )
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Color word")
                .accessibilityValue(
                    AppLocalizer.format(
                        "%@, ink color is hidden until answered",
                        AppLocalizer.text(trial.displayedWord)
                    )
                )

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
                    ForEach(colorOptions) { option in
                        Button {
                            submitAnswer(optionName: option.name)
                        } label: {
                            Text(LocalizedStringKey(option.name))
                                .font(.title3.weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: responseOptionMinHeight)
                                .background(option.color.opacity(0.18))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(option.color.opacity(0.9), lineWidth: 1.8)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var resultsView: some View {
        VStack(spacing: 28) {
            Text("Cognitive Flexibility Task Complete")
                .font(.largeTitle.bold())

            let focusScore = trials.isEmpty ? 0 : Double(correctCount) / Double(trials.count)
            Text(AppLocalizer.format("You got %d of %d correct", correctCount, trials.count))
                .font(.title3)

            Text(AppLocalizer.format("Score: %d%%", Int(focusScore * 100)))
                .font(.title)
                .foregroundStyle(appTheme.accentColor)

            if let switchCost {
                Text(AppLocalizer.format("Switch cost: %.2fs", switchCost))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            audioManager.playEncouragementSound()
        }
    }

    @ViewBuilder
    private var bottomPrimaryActionBar: some View {
        if !gameStarted {
            bottomActionContainer {
                Button {
                    startExercise()
                } label: {
                    Text("Start Flexibility Task")
                        .seniorPrimaryActionButton()
                }
                .buttonStyle(.plain)
            }
        } else if isComplete {
            bottomActionContainer {
                Button {
                    guard !isAdvancingToNext else { return }
                    isAdvancingToNext = true
                    gameVM.completeSignalSwitchGame(
                        score: focusScore,
                        responseLatencies: responseLatencies,
                        switchCost: switchCost,
                        trialResults: trialResults
                    )
                    gameVM.advanceAfterCompleting(route: .signalSwitch)
                } label: {
                    HStack {
                        Text("Next Task")
                        Image(systemName: "arrow.right")
                    }
                    .seniorPrimaryActionButton()
                }
                .buttonStyle(.plain)
                .disabled(isAdvancingToNext)
            }
        }
    }

    private var focusScore: Double {
        trials.isEmpty ? 0 : Double(correctCount) / Double(trials.count)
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

    private var contentWidthProbe: some View {
        GeometryReader { geometry in
            Color.clear
                .onAppear {
                    updateContentWidth(geometry.size.width)
                }
                .onValueChange(of: geometry.size.width) { updatedWidth in
                    updateContentWidth(updatedWidth)
                }
        }
    }

    private func updateContentWidth(_ width: CGFloat) {
        let clampedWidth = max(width, 0)
        guard abs(clampedWidth - measuredContentWidth) > 0.5 else { return }
        measuredContentWidth = clampedWidth
    }

    private func startExercise() {
        var generatedTrials: [SignalTrial] = []
        for _ in 0..<trialCount {
            guard let inkOption = colorOptions.randomElement() else { continue }
            let isCongruent = Double.random(in: 0...1) < congruentChance
            let displayedWord: String
            if isCongruent {
                displayedWord = inkOption.name
            } else {
                let wrongWordOptions = colorOptions.filter { $0.name != inkOption.name }
                displayedWord = wrongWordOptions.randomElement()?.name ?? inkOption.name
            }

            generatedTrials.append(
                SignalTrial(
                    displayedWord: displayedWord,
                    inkColorName: inkOption.name,
                    inkColor: inkOption.color,
                    isCongruent: isCongruent
                )
            )
        }

        trials = generatedTrials
        currentIndex = 0
        correctCount = 0
        isComplete = false
        isAdvancingToNext = false
        responseLatencies.removeAll()
        preSwitchLatencies.removeAll()
        postSwitchLatencies.removeAll()
        congruentLatencies.removeAll()
        incongruentLatencies.removeAll()
        trialResults.removeAll()
        didAnnounceRuleSwitch = false
        trialStartedAt = Date()
        withAnimation(shouldReduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85)) {
            gameStarted = true
        }

        let announcement = AppLocalizer.text("Start with Rule A: select the ink color. Mid-task the rule will switch.")
        audioManager.speak(announcement)
    }

    private func submitAnswer(optionName: String) {
        // rule switching is acualy realy confusing to code 
        // I think I got it right this time though?
        guard let trial = currentTrial else { return }
        let latency = max(Date().timeIntervalSince(trialStartedAt), 0)
        responseLatencies.append(latency)

        if isRuleSwitched {
            postSwitchLatencies.append(latency)
        } else {
            preSwitchLatencies.append(latency)
        }
        if trial.isCongruent {
            congruentLatencies.append(latency)
        } else {
            incongruentLatencies.append(latency)
        }

        let expectedAnswer = isRuleSwitched ? trial.displayedWord : trial.inkColorName
        let isCorrect = optionName == expectedAnswer
        trialResults.append(isCorrect)
        if isCorrect {
            correctCount += 1
            hapticsManager.successTap()
            audioManager.playCorrectSound()
        } else {
            hapticsManager.errorTap()
        }

        if currentIndex < trials.count - 1 {
            let nextIndex = currentIndex + 1
            withAnimation(shouldReduceMotion ? nil : .easeInOut(duration: 0.2)) {
                currentIndex = nextIndex
            }
            trialStartedAt = Date()

            if nextIndex == ruleSwitchIndex, !didAnnounceRuleSwitch {
                didAnnounceRuleSwitch = true
                let switchAnnouncement = AppLocalizer.text("Rule switch. Now ignore ink color and choose the word meaning.")
                audioManager.speak(switchAnnouncement)
                hapticsManager.lightTap()
            }
        } else {
            withAnimation(shouldReduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85)) {
                isComplete = true
            }
        }
    }
}

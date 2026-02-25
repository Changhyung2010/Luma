import SwiftUI

private enum PatternRecallPhase {
    case intro
    case showing
    case recalling
    case results
}

struct PatternRecallView: View {
    @EnvironmentObject var gameVM: GameViewModel
    @EnvironmentObject var progressManager: ProgressManager
    @EnvironmentObject var audioManager: AudioManager
    @EnvironmentObject var hapticsManager: HapticsManager
    @Environment(\.appTheme) private var appTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var reduceMotionEnabled = false

    @State private var phase: PatternRecallPhase = .intro
    @State private var sequence: [String] = []
    @State private var choices: [String] = []
    @State private var currentSymbol = "•"
    @State private var revealPosition = 0
    @State private var userSequence: [String] = []
    @State private var roundScore: Double = 0
    @State private var revealSessionID = UUID()
    @State private var measuredContentWidth: CGFloat = 0
    @State private var isAdvancingToNext = false
    @State private var showExitConfirmation = false

    private let symbolPool = ["🍎", "🔑", "🐱", "📘", "🎵", "🚗", "☀️", "🌿", "🔔", "🧩", "🎈", "🛶"]

    private var shouldReduceMotion: Bool {
        reduceMotion || reduceMotionEnabled
    }

    private var usesRegularLayout: Bool {
        horizontalSizeClass == .regular
    }

    private var contentMaxWidth: CGFloat {
        usesRegularLayout ? 1140 : .infinity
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

    private var showingSymbolMinHeight: CGFloat {
        usesRegularLayout ? 320 : 260
    }

    private var recallChoiceColumns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: 12),
            count: usesRegularLayout ? 5 : 4
        )
    }

    private var sequenceEntryCardWidth: CGFloat {
        ActivityCardSizing.columnWidth(
            contentWidth: layoutContentWidth,
            columns: sequenceLength,
            spacing: 10
        )
    }

    private var sequenceEntryCardMinHeight: CGFloat {
        ActivityCardSizing.clamp(sequenceEntryCardWidth * 0.72, lowerBound: 54, upperBound: 110)
    }

    private var sequenceEntryFontSize: CGFloat {
        ActivityCardSizing.clamp(sequenceEntryCardMinHeight * 0.46, lowerBound: 28, upperBound: 52)
    }

    private var recallChoiceCardWidth: CGFloat {
        ActivityCardSizing.columnWidth(
            contentWidth: layoutContentWidth,
            columns: usesRegularLayout ? 5 : 4,
            spacing: 12
        )
    }

    private var recallChoiceCardMinHeight: CGFloat {
        ActivityCardSizing.clamp(recallChoiceCardWidth * 0.78, lowerBound: 76, upperBound: 170)
    }

    private var recallChoiceEmojiSize: CGFloat {
        ActivityCardSizing.clamp(recallChoiceCardMinHeight * 0.5, lowerBound: 38, upperBound: 68)
    }

    private var recallChoiceCornerRadius: CGFloat {
        ActivityCardSizing.clamp(recallChoiceCardMinHeight * 0.22, lowerBound: 16, upperBound: 24)
    }

    private var difficultyTier: DifficultyTier {
        progressManager.difficultyProfile.memory
    }

    private var sequenceLength: Int {
        switch difficultyTier {
        case .gentle:
            return 4
        case .steady:
            return 5
        case .challenge:
            return 6
        }
    }

    private var distractorCount: Int {
        switch difficultyTier {
        case .gentle:
            return 2
        case .steady:
            return 3
        case .challenge:
            return 4
        }
    }

    private var revealDelay: Double {
        switch difficultyTier {
        case .gentle:
            return 1.3
        case .steady:
            return 1.05
        case .challenge:
            return 0.85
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
                    switch phase {
                    case .intro:
                        instructionView
                    case .showing:
                        showingView
                    case .recalling:
                        recallingView
                    case .results:
                        resultsView
                    }
                }
                .background(contentWidthProbe)
                .animation(shouldReduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.88), value: phase)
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
            let announcement = AppLocalizer.text("Working memory exercise for order and sequence recall.")
            audioManager.speak(announcement)
        }
        .onDisappear {
            revealSessionID = UUID()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomPrimaryActionBar
        }
    }

    private var instructionView: some View {
        VStack(spacing: 22) {
            Label("Working Memory Exercise", systemImage: "square.grid.2x2.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(appTheme.accentColor)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(appTheme.accentColor.opacity(0.12))
                .clipShape(Capsule())

            Text("Delayed Sequence Recall")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)

            Text(AppLocalizer.format("Personalized difficulty: %@", difficultyTier.title))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 12) {
                Text("Preview")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Text("🍎")
                    Image(systemName: "arrow.right")
                        .foregroundStyle(.secondary)
                    Text("🔔")
                    Image(systemName: "arrow.right")
                        .foregroundStyle(.secondary)
                    Text("🧩")
                }
                .font(.title2)
                .frame(maxWidth: .infinity)

                Divider()

                Text("Watch symbols, then tap them back in exactly the same sequence.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .seniorFriendlyCard(cornerRadius: 20)

            Text("This supports working memory and sequence recall.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var showingView: some View {
        VStack(spacing: 24) {
            Text("Memorize")
                .font(.headline)
                .foregroundStyle(.secondary)

            Text(AppLocalizer.format("Symbol %d/%d", min(revealPosition + 1, sequenceLength), sequenceLength))
                .font(.title3.weight(.semibold))

            Text(currentSymbol)
                .font(.system(size: 104))
                .frame(maxWidth: .infinity, minHeight: showingSymbolMinHeight)
                .background(appTheme.secondaryGroupedBackground)
                .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(Color(.separator).opacity(0.3), lineWidth: 1)
                )

            Text("Keep the order in mind. Recall starts automatically.")
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var recallingView: some View {
        VStack(spacing: 20) {
            Text("Now repeat the order")
                .font(.title2.bold())

            Text(AppLocalizer.format("Tap %d symbols in the same sequence.", sequenceLength))
                .font(.body)
                .foregroundStyle(.secondary)

            Text("Enter symbols in the exact order shown.")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 10)
                .background(appTheme.secondaryGroupedBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(appTheme.separatorColor, lineWidth: 1)
                )

            HStack(spacing: 10) {
                ForEach(0..<sequenceLength, id: \.self) { index in
                    Text(index < userSequence.count ? userSequence[index] : "◻︎")
                        .font(.system(size: sequenceEntryFontSize))
                        .frame(maxWidth: .infinity, minHeight: sequenceEntryCardMinHeight)
                        .background(appTheme.secondaryGroupedBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Your answer progress")
            .accessibilityValue(AppLocalizer.format("%d of %d symbols entered", userSequence.count, sequenceLength))

            LazyVGrid(columns: recallChoiceColumns, spacing: 12) {
                ForEach(choices, id: \.self) { symbol in
                    Button {
                        guard userSequence.count < sequenceLength else { return }
                        userSequence.append(symbol)
                        hapticsManager.lightTap()
                    } label: {
                        Text(symbol)
                            .font(.system(size: recallChoiceEmojiSize))
                            .frame(maxWidth: .infinity, minHeight: recallChoiceCardMinHeight)
                            .background(appTheme.secondaryGroupedBackground)
                            .clipShape(RoundedRectangle(cornerRadius: recallChoiceCornerRadius, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: recallChoiceCornerRadius, style: .continuous)
                                    .stroke(appTheme.separatorColor, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            Button {
                guard !userSequence.isEmpty else { return }
                _ = userSequence.popLast()
                hapticsManager.lightTap()
            } label: {
                Label("Undo", systemImage: "delete.left")
                    .font(.title3.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .background(appTheme.secondaryGroupedBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(appTheme.separatorColor, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var resultsView: some View {
        VStack(spacing: 24) {
            Text("Working Memory Task Complete")
                .font(.largeTitle.bold())

            Text(AppLocalizer.format("Score: %d%%", Int(roundScore * 100)))
                .font(.title)

            VStack(alignment: .leading, spacing: 8) {
                Text("Correct order")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(sequence.joined(separator: " "))
                    .font(.title3)

                Text("Your order")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 6)
                Text(userSequence.joined(separator: " "))
                    .font(.title3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(appTheme.secondaryGroupedBackground)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color(.separator).opacity(0.3), lineWidth: 1)
            )

            Spacer()
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            audioManager.playEncouragementSound()
        }
    }

    @ViewBuilder
    private var bottomPrimaryActionBar: some View {
        switch phase {
        case .intro:
            bottomActionContainer {
                Button {
                    startRound()
                } label: {
                    Text("Start Working Memory Task")
                        .seniorPrimaryActionButton()
                }
                .buttonStyle(.plain)
            }
        case .recalling:
            bottomActionContainer {
                Button {
                    checkAnswer()
                } label: {
                    Text("Check Order")
                        .seniorPrimaryActionButton(
                            background: userSequence.count == sequenceLength ? appTheme.accentColor : Color.gray.opacity(0.45),
                            minimumHeight: 58,
                            cornerRadius: 16
                        )
                }
                .buttonStyle(.plain)
                .disabled(userSequence.count != sequenceLength)
            }
        case .results:
            bottomActionContainer {
                Button {
                    guard !isAdvancingToNext else { return }
                    isAdvancingToNext = true
                    gameVM.completePatternRecallGame(score: roundScore)
                    gameVM.advanceAfterCompleting(route: .patternRecall)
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
        case .showing:
            EmptyView()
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

    private func startRound() {
        let safeLength = min(sequenceLength, symbolPool.count)
        sequence = Array(symbolPool.shuffled().prefix(safeLength))
        let distractors = symbolPool.filter { !sequence.contains($0) }
        choices = (sequence + Array(distractors.shuffled().prefix(distractorCount))).shuffled()
        userSequence.removeAll()
        roundScore = 0
        revealPosition = 0
        isAdvancingToNext = false
        currentSymbol = "•"
        phase = .showing

        let announcement = AppLocalizer.text("Watch the sequence, then repeat it in order.")
        audioManager.speak(announcement)
        revealSessionID = UUID()
        revealNextSymbol(index: 0, session: revealSessionID)
    }

    private func revealNextSymbol(index: Int, session: UUID) {
        guard session == revealSessionID else { return }

        if index < sequence.count {
            revealPosition = index
            currentSymbol = sequence[index]
            DispatchQueue.main.asyncAfter(deadline: .now() + revealDelay) {
                revealNextSymbol(index: index + 1, session: session)
            }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                guard session == revealSessionID else { return }
                currentSymbol = "•"
                withAnimation(shouldReduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.86)) {
                    phase = .recalling
                }
                let announcement = AppLocalizer.text("Now tap the symbols in the same order.")
                audioManager.speak(announcement)
            }
        }
    }

    private func checkAnswer() {
        let exactMatches = zip(sequence, userSequence).filter { $0 == $1 }.count
        roundScore = sequence.isEmpty ? 0 : Double(exactMatches) / Double(sequence.count)

        if roundScore >= 0.7 {
            hapticsManager.successTap()
            audioManager.playCorrectSound()
        } else {
            hapticsManager.errorTap()
        }

        withAnimation(shouldReduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.86)) {
            phase = .results
        }
    }
}

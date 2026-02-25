import SwiftUI

struct WordTile: Identifiable, Equatable {
    let id = UUID()
    let word: String
    let belongsToCategory: Bool
    var isSelected: Bool = false
}

struct WordRound {
    let category: String
    var tiles: [WordTile]
}

struct WordBridgeView: View {
    @EnvironmentObject var gameVM: GameViewModel
    @EnvironmentObject var progressManager: ProgressManager
    @EnvironmentObject var audioManager: AudioManager
    @EnvironmentObject var hapticsManager: HapticsManager
    @Environment(\.appTheme) private var appTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var reduceMotionEnabled = false
    
    @State private var currentRoundIndex = 0
    @State private var rounds: [WordRound] = []
    @State private var measuredContentWidth: CGFloat = 0
    
    @State private var totalCorrect = 0
    @State private var isSubmittingRound = false
    @State private var isAdvancingToNextExercise = false
    @State private var showExitConfirmation = false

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

    private var layoutContentWidth: CGFloat {
        if measuredContentWidth > 0 {
            return measuredContentWidth
        }
        return contentMaxWidth.isFinite ? contentMaxWidth : 390
    }

    private var wordGridColumns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: usesRegularLayout ? 12 : 10),
            count: usesRegularLayout ? 3 : 2
        )
    }

    private var wordCardWidth: CGFloat {
        ActivityCardSizing.columnWidth(
            contentWidth: layoutContentWidth,
            columns: usesRegularLayout ? 3 : 2,
            spacing: usesRegularLayout ? 12 : 10
        )
    }

    private var wordCardMinHeight: CGFloat {
        ActivityCardSizing.clamp(wordCardWidth * 0.44, lowerBound: 64, upperBound: 180)
    }

    private var wordCardFontSize: CGFloat {
        ActivityCardSizing.clamp(wordCardMinHeight * 0.28, lowerBound: 18, upperBound: 30)
    }

    private var wordCardCornerRadius: CGFloat {
        ActivityCardSizing.clamp(wordCardMinHeight * 0.2, lowerBound: 12, upperBound: 22)
    }

    private var difficultyTier: DifficultyTier {
        progressManager.difficultyProfile.language
    }

    private var roundsCount: Int {
        switch difficultyTier {
        case .gentle:
            return 3
        case .steady:
            return 4
        case .challenge:
            return 5
        }
    }

    private var targetWordsPerRound: Int {
        switch difficultyTier {
        case .gentle:
            return 4
        case .steady:
            return 5
        case .challenge:
            return 6
        }
    }

    private var distractorWordsPerRound: Int {
        targetWordsPerRound
    }

    private var totalPossibleDecisions: Int {
        rounds.reduce(0) { $0 + $1.tiles.count }
    }

    private let categoryBank: [(category: String, belongs: [String], distractors: [String])] = [
        (
            category: "Things in a Kitchen",
            belongs: ["Spoon", "Oven", "Cup", "Fridge", "Plate", "Pan", "Fork"],
            distractors: ["Pillow", "Hammer", "Cloud", "Boot", "Curtain", "Compass", "Drum"]
        ),
        (
            category: "Things that are Alive",
            belongs: ["Tree", "Dog", "Flower", "Fish", "Bird", "Grass", "Cat"],
            distractors: ["Rock", "Chair", "Cloud", "Laptop", "Lamp", "Window", "Shoe"]
        ),
        (
            category: "Things you wear",
            belongs: ["Hat", "Gloves", "Scarf", "Boots", "Jacket", "Socks", "Shirt"],
            distractors: ["Lamp", "Window", "Banana", "Clock", "Mug", "Brush", "Cable"]
        ),
        (
            category: "Things with Wheels",
            belongs: ["Car", "Bicycle", "Bus", "Stroller", "Skateboard", "Truck", "Scooter"],
            distractors: ["Towel", "Pillow", "Ladder", "Book", "Apple", "Bottle", "Spoon"]
        ),
        (
            category: "Things in a Bathroom",
            belongs: ["Soap", "Toothbrush", "Shampoo", "Towel", "Mirror", "Comb", "Toothpaste"],
            distractors: ["Sofa", "Piano", "Tent", "Helmet", "Cloud", "Basket", "Keyboard"]
        ),
        (
            category: "Things used for Writing",
            belongs: ["Pen", "Pencil", "Notebook", "Marker", "Eraser", "Paper", "Crayon"],
            distractors: ["Fork", "Pillow", "Bottle", "Sandal", "Pan", "Plant", "Clock"]
        ),
        (
            category: "Things in Nature",
            belongs: ["River", "Mountain", "Tree", "Cloud", "Leaf", "Rain", "Rock"],
            distractors: ["Keyboard", "Helmet", "Microwave", "Sofa", "Plate", "Monitor", "Spoon"]
        )
    ]
    
    var body: some View {
        ZStack {
            appTheme.groupedBackground
                .ignoresSafeArea()

            AdaptiveScreenScroll(
                maxContentWidth: contentMaxWidth,
                horizontalPadding: contentHorizontalPadding,
                contentAlignment: .center
            ) {
                VStack {
                    if currentRoundIndex < rounds.count {
                        gameView
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .opacity
                                )
                            )
                    } else {
                        finalSummaryView
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: .leading).combined(with: .opacity),
                                    removal: .opacity
                                )
                            )
                    }
                }
                .background(contentWidthProbe)
                .animation(shouldReduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.88), value: currentRoundIndex)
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
            buildRounds()
            guard !rounds.isEmpty else { return }
            let category = AppLocalizer.text(rounds[currentRoundIndex].category)
            let announcement = AppLocalizer.format("Category is: %@", category)
            audioManager.speak(announcement)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomPrimaryActionBar
        }
    }
    
    private var gameView: some View {
        VStack(spacing: 16) {
            HStack(alignment: .center, spacing: 8) {
                Text("Language Fluency Task")
                    .font(.headline)
                Spacer()
                Text(difficultyTier.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 6) {
                Text("Category:")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(LocalizedStringKey(rounds[currentRoundIndex].category))
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .allowsTightening(true)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(appTheme.separatorColor, lineWidth: 1)
                    )
            }

            Text("Tap all words that belong in this category.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)

            LazyVGrid(columns: wordGridColumns, spacing: usesRegularLayout ? 12 : 10) {
                ForEach($rounds[currentRoundIndex].tiles) { $tile in
                    Button {
                        hapticsManager.lightTap()
                        tile.isSelected.toggle()
                    } label: {
                        Text(LocalizedStringKey(tile.word))
                            .font(.system(size: wordCardFontSize, weight: .semibold, design: .rounded))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.6)
                            .allowsTightening(true)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, minHeight: wordCardMinHeight)
                            .background(tile.isSelected ? appTheme.accentColor.opacity(0.16) : Color(.systemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: wordCardCornerRadius, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: wordCardCornerRadius, style: .continuous)
                                    .stroke(
                                        tile.isSelected ? appTheme.accentColor : appTheme.separatorColor,
                                        lineWidth: tile.isSelected ? 2 : 1
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        AppLocalizer.format(
                            "%@, %@",
                            AppLocalizer.text(tile.word),
                            tile.isSelected ? AppLocalizer.text("Selected") : AppLocalizer.text("Not selected")
                        )
                    )
                }
            }
            .animation(shouldReduceMotion ? nil : .easeInOut(duration: 0.2), value: rounds[currentRoundIndex].tiles.map(\.isSelected))

        }
        .frame(maxWidth: .infinity)
    }
    
    private var finalSummaryView: some View {
        VStack(spacing: 32) {
            Text("Language Fluency Task Complete")
                .font(.largeTitle.bold())

            VStack(spacing: 12) {
                Text(AppLocalizer.format("You made %d correct decisions.", totalCorrect))
                    .font(.title2)
                Text("Your language skills are fantastic.")
                    .font(.body)
                    .foregroundColor(.secondary)
            }
            
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            audioManager.playEncouragementSound()
        }
    }

    @ViewBuilder
    private var bottomPrimaryActionBar: some View {
        if currentRoundIndex < rounds.count {
            bottomActionContainer {
                Button {
                    guard !isSubmittingRound else { return }
                    isSubmittingRound = true
                    hapticsManager.successTap()
                    checkAnswers()
                } label: {
                    Text("Check my answers")
                        .seniorPrimaryActionButton(cornerRadius: 14)
                }
                .buttonStyle(.plain)
                .disabled(isSubmittingRound)
            }
        } else {
            bottomActionContainer {
                Button {
                    guard !isAdvancingToNextExercise else { return }
                    isAdvancingToNextExercise = true
                    withAnimation(shouldReduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85)) {
                        gameVM.completeLanguageGame(score: languageScore)
                        gameVM.advanceAfterCompleting(route: .language)
                    }
                } label: {
                    HStack {
                        Text("Next Task")
                        Image(systemName: "arrow.right")
                    }
                    .seniorPrimaryActionButton()
                }
                .buttonStyle(.plain)
                .disabled(isAdvancingToNextExercise)
            }
        }
    }

    private var languageScore: Double {
        totalPossibleDecisions > 0 ? Double(totalCorrect) / Double(totalPossibleDecisions) : 0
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

    private func buildRounds() {
        currentRoundIndex = 0
        totalCorrect = 0
        isSubmittingRound = false
        isAdvancingToNextExercise = false

        let selectedTemplates = Array(categoryBank.shuffled().prefix(roundsCount))
        rounds = selectedTemplates.map { template in
            let targetWords = Array(template.belongs.shuffled().prefix(targetWordsPerRound))
            let distractors = Array(template.distractors.shuffled().prefix(distractorWordsPerRound))

            let tiles = (targetWords.map { WordTile(word: $0, belongsToCategory: true) } +
                         distractors.map { WordTile(word: $0, belongsToCategory: false) })
                .shuffled()
            return WordRound(category: template.category, tiles: tiles)
        }
    }
    
    private func checkAnswers() {
        guard rounds.indices.contains(currentRoundIndex) else {
            isSubmittingRound = false
            return
        }

        let currentRound = rounds[currentRoundIndex]
        let correctDecisions = currentRound.tiles.filter { tile in
            tile.isSelected == tile.belongsToCategory
        }.count
        totalCorrect += correctDecisions
        
        if currentRoundIndex < rounds.count - 1 {
            withAnimation(shouldReduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.88)) {
                currentRoundIndex += 1
            }
            let category = AppLocalizer.text(rounds[currentRoundIndex].category)
            let announcement = AppLocalizer.format("Category is: %@", category)
            audioManager.speak(announcement)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                isSubmittingRound = false
            }
        } else {
            withAnimation(shouldReduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.88)) {
                currentRoundIndex = rounds.count
            }
            isSubmittingRound = false
        }
    }
}

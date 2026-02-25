import SwiftUI

private struct SentenceTemplate {
    let stem: String
    let correctWord: String
    let distractors: [String]
}

private struct SentenceQuestion: Identifiable {
    let id = UUID()
    let stem: String
    let correctWord: String
    let options: [String]
}

struct SentenceSenseView: View {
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
    @State private var questions: [SentenceQuestion] = []
    @State private var currentIndex = 0
    @State private var correctAnswers = 0
    @State private var measuredContentWidth: CGFloat = 0
    @State private var isAdvancingToNextExercise = false
    @State private var showExitConfirmation = false

    private let questionBank: [SentenceTemplate] = [
        SentenceTemplate(stem: "He poured tea into the ___ .", correctWord: "cup", distractors: ["window", "shoe", "clock"]),
        SentenceTemplate(stem: "The mail was delivered by the ___ .", correctWord: "carrier", distractors: ["blanket", "mirror", "camera"]),
        SentenceTemplate(stem: "To stay dry in rain, she opened an ___ .", correctWord: "umbrella", distractors: ["eraser", "ladder", "pillow"]),
        SentenceTemplate(stem: "Birds build a ___ to hold their eggs.", correctWord: "nest", distractors: ["wallet", "helmet", "drawer"]),
        SentenceTemplate(stem: "The doctor listened to his chest with a ___ .", correctWord: "stethoscope", distractors: ["flashlight", "paintbrush", "teapot"]),
        SentenceTemplate(stem: "She used a map to find the ___ home.", correctWord: "way", distractors: ["flavor", "blanket", "engine"]),
        SentenceTemplate(stem: "Before bed, he set an ___ for 7 AM.", correctWord: "alarm", distractors: ["anchor", "cookie", "wallet"]),
        SentenceTemplate(stem: "The chef chopped carrots on a cutting ___ .", correctWord: "board", distractors: ["planet", "scarf", "violin"]),
        SentenceTemplate(stem: "After planting seeds, they watered the ___ .", correctWord: "soil", distractors: ["pencil", "radio", "pocket"]),
        SentenceTemplate(stem: "At a red light, drivers must ___ .", correctWord: "stop", distractors: ["whisper", "stitch", "float"]),
        SentenceTemplate(stem: "He wore gloves because his hands were ___ .", correctWord: "cold", distractors: ["round", "loud", "sweet"]),
        SentenceTemplate(stem: "The librarian asked everyone to stay ___ .", correctWord: "quiet", distractors: ["square", "salty", "empty"])
    ]

    private var shouldReduceMotion: Bool {
        reduceMotion || reduceMotionEnabled
    }

    private var usesRegularLayout: Bool {
        horizontalSizeClass == .regular
    }

    private var contentMaxWidth: CGFloat {
        usesRegularLayout ? 1100 : .infinity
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

    private var sentencePromptPadding: CGFloat {
        usesRegularLayout ? 24 : 20
    }

    private var optionMinHeight: CGFloat {
        ActivityCardSizing.clamp(
            layoutContentWidth * (usesRegularLayout ? 0.11 : 0.16),
            lowerBound: 68,
            upperBound: 140
        )
    }

    private var difficultyTier: DifficultyTier {
        progressManager.difficultyProfile.language
    }

    private var questionCount: Int {
        switch difficultyTier {
        case .gentle:
            return 5
        case .steady:
            return 7
        case .challenge:
            return 9
        }
    }

    private var currentQuestion: SentenceQuestion? {
        guard questions.indices.contains(currentIndex) else { return nil }
        return questions[currentIndex]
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
                        questionView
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
            let announcement = AppLocalizer.text("Language exercise for comprehension and word retrieval.")
            audioManager.speak(announcement)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomPrimaryActionBar
        }
    }

    private var instructionView: some View {
        VStack(spacing: 22) {
            Label("Language Fluency Task", systemImage: "text.bubble.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(appTheme.accentColor)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(appTheme.accentColor.opacity(0.12))
                .clipShape(Capsule())

            Text("Sentence Sense")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)

            Text(AppLocalizer.format("Personalized difficulty: %@", difficultyTier.title))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 12) {
                Text("He poured tea into the ___ .")
                    .font(.title3.weight(.semibold))
                HStack(spacing: 8) {
                    Text("cup")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(appTheme.accentColor.opacity(0.16))
                        .clipShape(Capsule())
                    Text("window")
                        .font(.subheadline)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(appTheme.secondaryGroupedBackground)
                        .clipShape(Capsule())
                }
            }
            .seniorFriendlyCard(cornerRadius: 20)

            Text("This supports semantic processing and language fluency.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var questionView: some View {
        VStack(spacing: 20) {
            HStack {
                Text(AppLocalizer.format("Question %d/%d", min(currentIndex + 1, questionCount), questionCount))
                    .font(.title3.weight(.semibold))
                Spacer()
            }
            .padding(.horizontal, 4)

            Text("Pick the word that best fits the sentence.")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 10)
                .background(appTheme.secondaryGroupedBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(appTheme.separatorColor, lineWidth: 1)
                )

            if let question = currentQuestion {
                Text(LocalizedStringKey(question.stem))
                    .font(.title2.bold())
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(sentencePromptPadding)
                    .background(appTheme.secondaryGroupedBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(Color(.separator).opacity(0.3), lineWidth: 1)
                    )
                    .accessibilityLabel("Sentence prompt")
                    .accessibilityValue(AppLocalizer.text(question.stem))

                VStack(spacing: 12) {
                    ForEach(question.options, id: \.self) { option in
                        Button {
                            submitAnswer(option)
                        } label: {
                            Text(LocalizedStringKey(option))
                                .font(.title3.weight(.semibold))
                                .lineLimit(2)
                                .minimumScaleFactor(0.6)
                                .allowsTightening(true)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, minHeight: optionMinHeight, alignment: .leading)
                                .padding(.horizontal, 16)
                                .background(appTheme.secondaryGroupedBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(appTheme.separatorColor, lineWidth: 1.3)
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
            Text("Language Fluency Task Complete")
                .font(.largeTitle.bold())

            let languageScore = questions.isEmpty ? 0 : Double(correctAnswers) / Double(questions.count)
            Text(AppLocalizer.format("You answered %d of %d correctly", correctAnswers, questions.count))
                .font(.title3)

            Text(AppLocalizer.format("Score: %d%%", Int(languageScore * 100)))
                .font(.title)
                .foregroundStyle(appTheme.accentColor)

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
                    Text("Start Language Task")
                        .seniorPrimaryActionButton()
                }
                .buttonStyle(.plain)
            }
        } else if isComplete {
            bottomActionContainer {
                Button {
                    guard !isAdvancingToNextExercise else { return }
                    isAdvancingToNextExercise = true
                    gameVM.completeSentenceSenseGame(score: languageScore)
                    gameVM.advanceAfterCompleting(route: .sentenceSense)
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
        questions.isEmpty ? 0 : Double(correctAnswers) / Double(questions.count)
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
        let selectedTemplates = Array(questionBank.shuffled().prefix(questionCount))
        questions = selectedTemplates.map { template in
            let options = ([template.correctWord] + Array(template.distractors.shuffled().prefix(2))).shuffled()
            return SentenceQuestion(stem: template.stem, correctWord: template.correctWord, options: options)
        }

        currentIndex = 0
        correctAnswers = 0
        isComplete = false
        isAdvancingToNextExercise = false
        withAnimation(shouldReduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85)) {
            gameStarted = true
        }

        let announcement = AppLocalizer.text("Choose the word that completes each sentence.")
        audioManager.speak(announcement)
    }

    private func submitAnswer(_ selectedWord: String) {
        guard let question = currentQuestion else { return }
        let isCorrect = selectedWord == question.correctWord
        if isCorrect {
            correctAnswers += 1
            hapticsManager.successTap()
            audioManager.playCorrectSound()
        } else {
            hapticsManager.errorTap()
        }

        if currentIndex < questions.count - 1 {
            withAnimation(shouldReduceMotion ? nil : .easeInOut(duration: 0.2)) {
                currentIndex += 1
            }
        } else {
            withAnimation(shouldReduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85)) {
                isComplete = true
            }
        }
    }
}

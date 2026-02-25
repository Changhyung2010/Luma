import SwiftUI

struct MemoryObject: Identifiable, Equatable {
    let id = UUID()
    let emoji: String
    let name: String
}

enum GamePhase {
    case studying
    case recalling
    case results
}

struct MemoryGardenView: View {
    @EnvironmentObject var gameVM: GameViewModel
    @EnvironmentObject var progressManager: ProgressManager
    @EnvironmentObject var audioManager: AudioManager
    @EnvironmentObject var hapticsManager: HapticsManager
    @Environment(\.appTheme) private var appTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var reduceMotionEnabled = false
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false
    
    @State private var phase: GamePhase = .studying
    @State private var studyTimer: Int = 15
    @State private var activeTimer: Timer?
    @State private var selectedObjects: Set<UUID> = []
    @State private var correctObjects: [MemoryObject] = []
    @State private var distractorObjects: [MemoryObject] = []
    @State private var allObjects: [MemoryObject] = []
    @State private var measuredContentWidth: CGFloat = 0
    @State private var isAdvancingToFocus = false
    @State private var showExitConfirmation = false

    private var shouldReduceMotion: Bool {
        reduceMotion || reduceMotionEnabled
    }

    private var usesRegularLayout: Bool {
        horizontalSizeClass == .regular
    }

    private var contentMaxWidth: CGFloat {
        usesRegularLayout ? 1180 : .infinity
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

    private var studyGridColumns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: usesRegularLayout ? 24 : 20),
            count: usesRegularLayout ? 4 : 3
        )
    }

    private var studyCardWidth: CGFloat {
        ActivityCardSizing.columnWidth(
            contentWidth: layoutContentWidth,
            columns: usesRegularLayout ? 4 : 3,
            spacing: usesRegularLayout ? 24 : 20
        )
    }

    private var studyCardMinHeight: CGFloat {
        ActivityCardSizing.clamp(studyCardWidth * 0.82, lowerBound: 130, upperBound: 230)
    }

    private var studyEmojiFontSize: CGFloat {
        ActivityCardSizing.clamp(studyCardMinHeight * 0.38, lowerBound: 50, upperBound: 86)
    }

    private var recallGridColumns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: usesRegularLayout ? 18 : 16),
            count: usesRegularLayout ? 4 : 3
        )
    }

    private var recallCardWidth: CGFloat {
        ActivityCardSizing.columnWidth(
            contentWidth: layoutContentWidth,
            columns: usesRegularLayout ? 4 : 3,
            spacing: usesRegularLayout ? 18 : 16
        )
    }

    private var recallCardMinHeight: CGFloat {
        ActivityCardSizing.clamp(recallCardWidth * 0.8, lowerBound: 114, upperBound: 210)
    }

    private var recallEmojiFontSize: CGFloat {
        ActivityCardSizing.clamp(recallCardMinHeight * 0.35, lowerBound: 40, upperBound: 76)
    }

    private var resultsGridColumns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: 12),
            count: usesRegularLayout ? 4 : 3
        )
    }

    private var resultsCardWidth: CGFloat {
        ActivityCardSizing.columnWidth(
            contentWidth: layoutContentWidth,
            columns: usesRegularLayout ? 4 : 3,
            spacing: 12
        )
    }

    private var resultsCardMinHeight: CGFloat {
        ActivityCardSizing.clamp(resultsCardWidth * 0.58, lowerBound: 64, upperBound: 126)
    }

    private var resultsStatusIconSize: CGFloat {
        ActivityCardSizing.clamp(resultsCardMinHeight * 0.34, lowerBound: 20, upperBound: 34)
    }

    private var difficultyTier: DifficultyTier {
        progressManager.difficultyProfile.memory
    }

    private var studyObjectCount: Int {
        switch difficultyTier {
        case .gentle:
            return 5
        case .steady:
            return 6
        case .challenge:
            return 8
        }
    }

    private var distractorCount: Int {
        switch difficultyTier {
        case .gentle:
            return 4
        case .steady:
            return 6
        case .challenge:
            return 8
        }
    }

    private var initialStudySeconds: Int {
        switch difficultyTier {
        case .gentle:
            return 18
        case .steady:
            return 15
        case .challenge:
            return 12
        }
    }
    
    let objectsPool: [MemoryObject] = [
        MemoryObject(emoji: "🍎", name: "Apple"),
        MemoryObject(emoji: "🔑", name: "Key"),
        MemoryObject(emoji: "🐱", name: "Cat"),
        MemoryObject(emoji: "📖", name: "Book"),
        MemoryObject(emoji: "👓", name: "Glasses"),
        MemoryObject(emoji: "📱", name: "Phone"),
        MemoryObject(emoji: "🐶", name: "Dog"),
        MemoryObject(emoji: "🌸", name: "Flower"),
        MemoryObject(emoji: "🎵", name: "Music note"),
        MemoryObject(emoji: "🚗", name: "Car"),
        MemoryObject(emoji: "☂️", name: "Umbrella"),
        MemoryObject(emoji: "🎸", name: "Guitar"),
        MemoryObject(emoji: "🕶️", name: "Sunglasses"),
        MemoryObject(emoji: "🧩", name: "Puzzle piece"),
        MemoryObject(emoji: "⌚️", name: "Watch"),
        MemoryObject(emoji: "🪴", name: "Plant"),
        MemoryObject(emoji: "🧸", name: "Teddy bear"),
        MemoryObject(emoji: "🧃", name: "Juice box"),
        MemoryObject(emoji: "🧢", name: "Cap"),
        MemoryObject(emoji: "🧦", name: "Socks")
    ]
    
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
                    case .studying:
                        studyView
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .opacity
                                )
                            )
                    case .recalling:
                        recallView
                            .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    case .results:
                        resultsView
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: .leading).combined(with: .opacity),
                                    removal: .opacity
                                )
                            )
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
            setupGame()
        }
        .onDisappear {
            activeTimer?.invalidate()
            activeTimer = nil
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomPrimaryActionBar
        }
    }
    
    private var studyView: some View {
        VStack(spacing: 32) {
            Text("Working Memory Exercise")
                .font(.headline)
                .foregroundColor(.secondary)

            Text(AppLocalizer.format("Personalized difficulty: %@", difficultyTier.title))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            
            Text("Study the stimulus set, then recall it after delay.")
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            Text("This uses delayed-recall memory training.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            
            HStack {
                Image(systemName: "timer")
                    .accessibilityHidden(true)
                Text(AppLocalizer.format("%d seconds remaining", studyTimer))
                    .font(.title3.monospacedDigit())
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Time remaining")
            .accessibilityValue(AppLocalizer.format("%d seconds", studyTimer))
            
            LazyVGrid(columns: studyGridColumns, spacing: usesRegularLayout ? 24 : 20) {
                ForEach(correctObjects) { object in
                    VStack {
                        Text(object.emoji)
                            .font(.system(size: studyEmojiFontSize))
                        Text(LocalizedStringKey(object.name))
                            .font(.title3.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: studyCardMinHeight)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(Color.white.opacity(0.5), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
                    .accessibilityLabel(AppLocalizer.text(object.name))
                }
            }
            .padding()
            
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            let announcement = AppLocalizer.text("Look carefully. Try to remember these objects.")
            audioManager.speak(announcement)
            startTimer()
        }
    }
    
    private var recallView: some View {
        VStack(spacing: 24) {
            Text("Phase 2: Recall")
                .font(.headline)
                .foregroundColor(.secondary)
            
            Text("Which objects did you see?")
                .font(.title2.bold())
            
            Text("Tap the objects you remember. Take your time.")
                .font(.body)
                .foregroundColor(.secondary)

            Text("Choose every item you saw in Phase 1.")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 10)
                .background(appTheme.secondaryGroupedBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(appTheme.separatorColor, lineWidth: 1)
                )
            
            LazyVGrid(columns: recallGridColumns, spacing: usesRegularLayout ? 18 : 16) {
                ForEach(allObjects) { object in
                    Button {
                        hapticsManager.lightTap()
                        if selectedObjects.contains(object.id) {
                            selectedObjects.remove(object.id)
                        } else {
                            selectedObjects.insert(object.id)
                        }
                    } label: {
                        VStack {
                            Text(object.emoji)
                                .font(.system(size: recallEmojiFontSize))
                            Text(LocalizedStringKey(object.name))
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity, minHeight: recallCardMinHeight)
                        .background(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: 24)
                                .fill(selectedObjects.contains(object.id) ? appTheme.accentColor.opacity(0.12) : Color.clear)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24)
                                .stroke(selectedObjects.contains(object.id) ? appTheme.accentColor : Color.white.opacity(0.4), lineWidth: selectedObjects.contains(object.id) ? 2 : 1)
                        )
                        .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        AppLocalizer.format(
                            "%@, %@",
                            AppLocalizer.text(object.name),
                            selectedObjects.contains(object.id) ? AppLocalizer.text("Selected") : AppLocalizer.text("Not selected")
                        )
                    )
                }
            }
            .animation(shouldReduceMotion ? nil : .easeInOut(duration: 0.2), value: selectedObjects)
            .padding(.horizontal, 4)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            let announcement = AppLocalizer.text("Which objects did you see? Tap the objects you remember.")
            audioManager.speak(announcement)
        }
    }
    
    private var resultsView: some View {
        VStack(spacing: 32) {
            Text("Working Memory Exercise Complete")
                .font(.largeTitle.bold())

            VStack(spacing: 8) {
                Text(AppLocalizer.format("%d out of %d correct", recalledCorrectCount, totalStudyObjects))
                    .font(.title2)
                
                Text(memoryScore >= 0.8 ? "Wonderful memory!" : "Every session helps. You're doing great!")
                    .font(.body)
                    .foregroundColor(.secondary)
            }
            
            LazyVGrid(columns: resultsGridColumns, spacing: 12) {
                ForEach(correctObjects) { object in
                    let remembered = selectedObjects.contains(object.id)
                    HStack(spacing: 10) {
                        Text(object.emoji)
                            .accessibilityHidden(true)
                        if remembered {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: resultsStatusIconSize, weight: .semibold))
                                .foregroundColor(highContrastEnabled ? .primary : .forestGreen)
                        } else {
                            Image(systemName: "exclamationmark.circle.fill")
                                .font(.system(size: resultsStatusIconSize, weight: .semibold))
                                .foregroundColor(highContrastEnabled ? .secondary : .orange)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: resultsCardMinHeight)
                    .padding()
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(
                        AppLocalizer.format(
                            "%@, %@",
                            AppLocalizer.text(object.name),
                            remembered ? AppLocalizer.text("remembered") : AppLocalizer.text("missed")
                        )
                    )
                }
            }
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            audioManager.playEncouragementSound()
        }
    }

    @ViewBuilder
    private var bottomPrimaryActionBar: some View {
        if phase == .recalling {
            bottomActionContainer {
                Button {
                    hapticsManager.successTap()
                    finishRecall()
                } label: {
                    Text("I'm Done")
                        .seniorPrimaryActionButton(cornerRadius: 20)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("I am done")
                .accessibilityHint("Double tap when you have finished selecting objects")
            }
        } else if phase == .results {
            bottomActionContainer {
                Button {
                    guard !isAdvancingToFocus else { return }
                    isAdvancingToFocus = true
                    withAnimation(shouldReduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85)) {
                        gameVM.completeMemoryGame(score: memoryScore)
                        gameVM.advanceAfterCompleting(route: .memory)
                    }
                } label: {
                    HStack {
                        Text("Next Task")
                        Image(systemName: "arrow.right")
                    }
                    .seniorPrimaryActionButton()
                }
                .buttonStyle(.plain)
                .disabled(isAdvancingToFocus)
            }
        }
    }

    private var recalledCorrectCount: Int {
        selectedObjects.filter { selectedID in
            correctObjects.contains { $0.id == selectedID }
        }.count
    }

    private var totalStudyObjects: Int {
        correctObjects.count
    }

    private var memoryScore: Double {
        guard totalStudyObjects > 0 else { return 0 }
        return Double(recalledCorrectCount) / Double(totalStudyObjects)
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
    
    private func setupGame() {
        // resetting everything... why is this so messy ugh
        activeTimer?.invalidate()
        activeTimer = nil
        phase = .studying
        isAdvancingToFocus = false
        selectedObjects.removeAll()
        studyTimer = initialStudySeconds

        var pool = objectsPool.shuffled()
        let safeStudyCount = min(studyObjectCount, max(pool.count / 2, 1))
        correctObjects = Array(pool.prefix(safeStudyCount))
        pool.removeFirst(safeStudyCount)

        let safeDistractorCount = min(distractorCount, pool.count)
        distractorObjects = Array(pool.prefix(safeDistractorCount)) // shown during recall as decoys
        allObjects = (correctObjects + distractorObjects).shuffled()
    }
    
    private func startTimer() {
        activeTimer?.invalidate()
        activeTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { timer in
            if studyTimer > 1 {
                studyTimer -= 1
            } else {
                timer.invalidate()
                activeTimer = nil
                withAnimation(shouldReduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.88)) {
                    phase = .recalling
                }
            }
        }
    }
    
    private func finishRecall() {
        withAnimation(shouldReduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.88)) {
            phase = .results
        }
    }
}

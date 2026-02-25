import SwiftUI

private enum GlassFlowPhase {
    case intro
    case active
    case results
}

private struct GlassOrb: Identifiable, Equatable {
    let id = UUID()
    let value: Int
    let x: CGFloat
    let y: CGFloat
    let tint: Color
}

struct GlassFlowView: View {
    @EnvironmentObject var gameVM: GameViewModel
    @EnvironmentObject var progressManager: ProgressManager
    @EnvironmentObject var audioManager: AudioManager
    @EnvironmentObject var hapticsManager: HapticsManager
    @Environment(\.appTheme) private var appTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var reduceMotionEnabled = false

    @State private var phase: GlassFlowPhase = .intro
    @State private var orbs: [GlassOrb] = []
    @State private var nextTarget = 1
    @State private var mistakes = 0
    @State private var elapsedSeconds: Double = 0
    @State private var startTime = Date()
    @State private var elapsedTimer: Timer?
    @State private var finalScore: Double = 0
    @State private var isAdvancingToResults = false
    @State private var showExitConfirmation = false

    private var shouldReduceMotion: Bool {
        reduceMotion || reduceMotionEnabled
    }

    private var usesRegularLayout: Bool {
        horizontalSizeClass == .regular
    }

    private var contentMaxWidth: CGFloat {
        usesRegularLayout ? 1200 : .infinity
    }

    private var contentHorizontalPadding: CGFloat {
        usesRegularLayout ? 30 : AppLayoutMetrics.horizontalPadding
    }

    private var supportsGlassEffect: Bool {
        if #available(iOS 26.0, *) {
            return true
        }
        return false
    }

    private var difficultyTier: DifficultyTier {
        progressManager.difficultyProfile.focus
    }

    private var orbCount: Int {
        switch difficultyTier {
        case .gentle:
            return 6
        case .steady:
            return 8
        case .challenge:
            return 10
        }
    }

    private var targetCompletionSeconds: Double {
        switch difficultyTier {
        case .gentle:
            return 18
        case .steady:
            return 15
        case .challenge:
            return 12
        }
    }

    private var orbSize: CGFloat {
        let baseSize: CGFloat
        switch difficultyTier {
        case .gentle:
            baseSize = 82
        case .steady:
            baseSize = 76
        case .challenge:
            baseSize = 70
        }
        return usesRegularLayout ? (baseSize + 8) : baseSize
    }

    private var orbPanelHeight: CGFloat {
        usesRegularLayout ? 500 : 380
    }

    private var resultsCardMaxWidth: CGFloat {
        usesRegularLayout ? 840 : 520
    }

    private var elapsedText: String {
        String(format: "%.1fs", elapsedSeconds)
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [appTheme.groupedBackground, appTheme.secondaryGroupedBackground],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            AdaptiveScreenScroll(
                maxContentWidth: contentMaxWidth,
                horizontalPadding: contentHorizontalPadding
            ) {
                VStack {
                    switch phase {
                    case .intro:
                        introView
                    case .active:
                        activeView
                    case .results:
                        resultsView
                    }
                }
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
            let announcement = AppLocalizer.text("Processing speed task. Tap numbers in ascending order.")
            audioManager.speak(announcement)
        }
        .onDisappear {
            stopElapsedTimer()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomPrimaryActionBar
        }
    }

    private var introView: some View {
        VStack(spacing: 22) {
            Label("Processing Speed Task", systemImage: "sparkles.rectangle.stack.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(appTheme.accentColor)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(appTheme.accentColor.opacity(0.12))
                .clipShape(Capsule())

            Text("Timed Sequence Scan")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)

            Text(AppLocalizer.format("Personalized difficulty: %@", difficultyTier.title))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 12) {
                sequenceIntroPreview

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Label(
                        AppLocalizer.format("Tap 1 through %d in ascending order", orbCount),
                        systemImage: "arrow.up.right.circle"
                    )
                    Label("Wrong tap adds a mistake", systemImage: "exclamationmark.triangle")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            .seniorFriendlyCard(cornerRadius: 22)

            Text("Trains visual search, sequencing, and selective attention.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            if !supportsGlassEffect {
                Text("Liquid glass visuals require iOS 26 or newer.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var sequenceIntroPreview: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Preview")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                sequenceIntroButton(1)
                Image(systemName: "arrow.right")
                    .foregroundStyle(.secondary)
                sequenceIntroButton(2)
                Image(systemName: "arrow.right")
                    .foregroundStyle(.secondary)
                sequenceIntroButton(3)
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func sequenceIntroButton(_ value: Int) -> some View {
        if #available(iOS 26.0, *) {
            Button { } label: {
                Text("\(value)")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .frame(width: 52, height: 52)
                    .foregroundStyle(.primary)
            }
            .buttonStyle(.glass(.regular))
            .buttonBorderShape(.circle)
            .allowsHitTesting(false)
        } else {
            Text("\(value)")
                .font(.system(size: 22, weight: .black, design: .rounded))
                .frame(width: 52, height: 52)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(
                    Circle()
                        .stroke(appTheme.separatorColor, lineWidth: 1)
                )
        }
    }

    private var activeView: some View {
        VStack(spacing: 18) {
            HStack(spacing: 10) {
                metricBadge(title: "Next", value: "\(nextTarget)")
                metricBadge(title: "Mistakes", value: "\(mistakes)")
                metricBadge(title: "Time", value: elapsedText)
            }

            ProgressView(value: Double(nextTarget - 1), total: Double(orbCount))
                .tint(appTheme.accentColor)
                .padding(.horizontal, 6)

            Text("Tap the next number in order.")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 10)
                .background(appTheme.secondaryGroupedBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(appTheme.separatorColor, lineWidth: 1)
                )

            glassPanel {
                GeometryReader { geometry in
                    ZStack {
                        ForEach(orbs) { orb in
                            orbButton(for: orb)
                            .position(
                                x: orb.x * geometry.size.width,
                                y: orb.y * geometry.size.height
                            )
                            .accessibilityLabel(AppLocalizer.format("Number %d", orb.value))
                            .accessibilityHint("Tap in ascending order")
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(height: orbPanelHeight)
            }

            Text(AppLocalizer.format("Tap %d next", nextTarget))
                .font(.headline)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var resultsView: some View {
        VStack(spacing: 24) {
            Text("Processing Speed Task Complete")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)

            Text(AppLocalizer.format("Score: %d%%", Int(finalScore * 100)))
                .font(.system(size: 48, weight: .heavy, design: .rounded))
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .foregroundStyle(appTheme.accentColor)

            VStack(alignment: .leading, spacing: 8) {
                Text(AppLocalizer.format("Mistakes: %d", mistakes))
                Text(AppLocalizer.format("Time: %@", elapsedText))
                Text(AppLocalizer.format("Target time: %ds", Int(targetCompletionSeconds)))
            }
            .font(.title3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(appTheme.secondaryGroupedBackground)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(appTheme.separatorColor, lineWidth: 1)
            )
        }
        .centeredContentWidth(maxWidth: resultsCardMaxWidth)
        .padding(.horizontal)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .onAppear {
            audioManager.playEncouragementSound()
        }
    }

    @ViewBuilder
    private var bottomPrimaryActionBar: some View {
        if phase == .intro {
            bottomActionContainer {
                Button {
                    startRound()
                } label: {
                    Text("Start Processing Speed Task")
                        .seniorPrimaryActionButton()
                }
                .buttonStyle(.plain)
            }
        } else if phase == .results {
            bottomActionContainer {
                Button {
                    guard !isAdvancingToResults else { return }
                    isAdvancingToResults = true
                    gameVM.completeGlassFlowGame(score: finalScore)
                    gameVM.advanceAfterCompleting(route: .glassFlow)
                } label: {
                    HStack {
                        Text("See Final Results")
                        Image(systemName: "arrow.right")
                    }
                    .seniorPrimaryActionButton()
                }
                .buttonStyle(.plain)
                .disabled(isAdvancingToResults)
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

    @ViewBuilder
    private func orbButton(for orb: GlassOrb) -> some View {
        if #available(iOS 26.0, *) {
            Button {
                handleTap(on: orb)
            } label: {
                Text("\(orb.value)")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .frame(width: orbSize, height: orbSize)
                    .foregroundStyle(.primary)
            }
            .buttonStyle(.glass(.regular.interactive()))
            .buttonBorderShape(.circle)
        } else {
            Button {
                handleTap(on: orb)
            } label: {
                orbView(for: orb)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private func glassPanel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        if #available(iOS 26.0, *) {
            content()
                .padding(10)
                .background(Color.white.opacity(0.001))
                .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(Color.white.opacity(0.45), lineWidth: 1)
                )
        } else {
            content()
                .padding(10)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(Color.white.opacity(0.32), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.06), radius: 10, y: 4)
        }
    }

    @ViewBuilder
    private func orbView(for orb: GlassOrb) -> some View {
        ZStack {
            Circle()
                .fill(orb.tint.opacity(0.25))
            Text("\(orb.value)")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundStyle(.primary)
        }
        .frame(width: orbSize, height: orbSize)
        .background(.ultraThinMaterial, in: Circle())
        .overlay(
            Circle()
                .stroke(orb.tint.opacity(0.75), lineWidth: 1.2)
        )
        .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
    }

    private func metricBadge(title: String, value: String) -> some View {
        Group {
            if #available(iOS 26.0, *) {
                VStack(spacing: 2) {
                    Text(LocalizedStringKey(title))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(value)
                        .font(.headline.monospacedDigit())
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.001))
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                VStack(spacing: 2) {
                    Text(LocalizedStringKey(title))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(value)
                        .font(.headline.monospacedDigit())
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(appTheme.secondaryGroupedBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color(.separator).opacity(0.2), lineWidth: 1)
                )
            }
        }
    }

    private func startRound() {
        let hues: [Double] = [0.52, 0.56, 0.60, 0.64, 0.70]
        let positions = makeOrbPositions(count: orbCount)
        orbs = positions.enumerated().map { index, point in
            GlassOrb(
                value: index + 1,
                x: point.x,
                y: point.y,
                tint: Color(hue: hues[index % hues.count], saturation: 0.72, brightness: 0.95)
            )
        }
        .shuffled()

        nextTarget = 1
        mistakes = 0
        finalScore = 0
        elapsedSeconds = 0
        isAdvancingToResults = false
        phase = .active
        startElapsedTimer()
        let announcement = AppLocalizer.format("Tap numbers from one to %@ in order.", String(orbCount))
        audioManager.speak(announcement)
    }

    private func makeOrbPositions(count: Int) -> [(x: CGFloat, y: CGFloat)] {
        let columns = count <= 6 ? 3 : 4
        let rows = Int(ceil(Double(count) / Double(columns)))
        var positions: [(x: CGFloat, y: CGFloat)] = []

        for row in 0..<rows {
            for column in 0..<columns {
                let xBase = CGFloat(column + 1) / CGFloat(columns + 1)
                let yBase = CGFloat(row + 1) / CGFloat(rows + 1)
                let jitterX = CGFloat.random(in: -0.06...0.06)
                let jitterY = CGFloat.random(in: -0.07...0.07)
                positions.append(
                    (
                        x: min(max(xBase + jitterX, 0.12), 0.88),
                        y: min(max(yBase + jitterY, 0.14), 0.86)
                    )
                )
            }
        }

        return Array(positions.shuffled().prefix(count))
    }

    private func handleTap(on orb: GlassOrb) {
        // orb clicking is super satisfying
        // might need to make them bigger later
        guard phase == .active else { return }

        if orb.value == nextTarget {
            hapticsManager.successTap()
            audioManager.playCorrectSound()
            withAnimation(shouldReduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8)) {
                orbs.removeAll { $0.id == orb.id }
                nextTarget += 1
            }

            if nextTarget > orbCount {
                completeRound()
            }
        } else {
            mistakes += 1
            hapticsManager.errorTap()
        }
    }

    private func startElapsedTimer() {
        stopElapsedTimer()
        startTime = Date()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            elapsedSeconds = Date().timeIntervalSince(startTime)
        }
    }

    private func stopElapsedTimer() {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
    }

    private func completeRound() {
        stopElapsedTimer()
        let elapsed = max(elapsedSeconds, 0.1)
        let accuracy = max(0, Double(orbCount - mistakes) / Double(orbCount))
        let speed = min(1.0, targetCompletionSeconds / elapsed)
        finalScore = min(max((accuracy * 0.75) + (speed * 0.25), 0), 1)

        withAnimation(shouldReduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85)) {
            phase = .results
        }
    }
}

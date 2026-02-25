import SwiftUI
import UIKit

struct ResultsView: View {
    @EnvironmentObject var gameVM: GameViewModel
    @EnvironmentObject var progressManager: ProgressManager
    @EnvironmentObject var audioManager: AudioManager
    @EnvironmentObject var hapticsManager: HapticsManager
    @Environment(\.appTheme) private var appTheme
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var reduceMotionEnabled = false
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false
    @AppStorage(AppSettingsKeys.simplifiedModeEnabled) private var simplifiedModeEnabled = false

    @State private var showScores = false

    private var finalScore: CognitiveScore? {
        gameVM.finalResult
    }

    private var indexSnapshots: [DomainIndexSnapshot] {
        let order = CognitiveIndexDomain.allCases
        return progressManager.domainIndexes.sorted { left, right in
            let leftIndex = order.firstIndex(of: left.domain) ?? 0
            let rightIndex = order.firstIndex(of: right.domain) ?? 0
            return leftIndex < rightIndex
        }
    }

    private var shouldReduceMotion: Bool {
        reduceMotion || reduceMotionEnabled
    }

    private var screenBackgroundColor: Color {
        if highContrastEnabled {
            return colorScheme == .dark ? .black : .white
        }
        return appTheme.groupedBackground
    }

    private var cardColor: Color {
        highContrastEnabled ? Color(.systemBackground) : appTheme.secondaryGroupedBackground
    }

    private var borderColor: Color {
        highContrastEnabled ? Color.primary.opacity(0.7) : appTheme.separatorColor
    }

    private var borderWidth: CGFloat { highContrastEnabled ? 1.5 : 1 }

    var body: some View {
        ZStack {
            screenBackgroundColor
                .ignoresSafeArea()

            AdaptiveScreenScroll(topPadding: 22, bottomPadding: 20) {
                content
                    .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            if gameVM.sessionComplete {
                revealScores()
                return
            }

            gameVM.finishSession()
            if let score = gameVM.finalResult {
                progressManager.saveScore(score)
            }
            audioManager.playCompletionSound()
            let announcement = AppLocalizer.text("Session complete. Great consistency today.")
            audioManager.speak(announcement)
            hapticsManager.successTap()
            revealScores()
        }
    }

    private var content: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Text("Session Complete")
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                Text("Domain indexes updated with your latest session.")
                    .font(.title3)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 8)

            if let score = finalScore {
                compositeIndexGauge(score: score)
                    .opacity(showScores ? 1 : 0)
                    .animation(shouldReduceMotion ? nil : .easeOut(duration: 0.4).delay(0.05), value: showScores)

                domainIndexesSection
                    .opacity(showScores ? 1 : 0)
                    .animation(shouldReduceMotion ? nil : .easeOut(duration: 0.45).delay(0.15), value: showScores)

                messageCard(score: score)
                    .opacity(showScores ? 1 : 0)
                    .animation(shouldReduceMotion ? nil : .easeOut(duration: 0.45).delay(0.25), value: showScores)

                if score.responseTimeMean != nil, !simplifiedModeEnabled {
                    attentionMetricsCard(score: score)
                        .opacity(showScores ? 1 : 0)
                        .animation(shouldReduceMotion ? nil : .easeOut(duration: 0.45).delay(0.32), value: showScores)
                }
            }

            if !simplifiedModeEnabled {
                stabilityCard
                    .opacity(showScores ? 1 : 0)
                    .animation(shouldReduceMotion ? nil : .easeOut(duration: 0.45).delay(0.35), value: showScores)
            }

            if progressManager.currentStreak > 0 {
                streakCard
                    .opacity(showScores ? 1 : 0)
                    .animation(shouldReduceMotion ? nil : .easeOut(duration: 0.45).delay(0.45), value: showScores)
            }

            Spacer(minLength: 20)

            Button {
                hapticsManager.lightTap()
                gameVM.returnToHome()
            } label: {
                Text("Return to Home")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(appTheme.accentColor)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .opacity(showScores ? 1 : 0)
            .animation(shouldReduceMotion ? nil : .easeOut(duration: 0.45).delay(0.55), value: showScores)
        }
    }

    private func compositeIndexGauge(score: CognitiveScore) -> some View {
        ZStack {
            Circle()
                .stroke(Color.gray.opacity(0.2), lineWidth: 16)

            Circle()
                .trim(from: 0, to: showScores ? score.overallScore : 0)
                .stroke(
                    LinearGradient(
                        colors: [appTheme.accentColor, appTheme.accentColor.opacity(0.65)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    style: StrokeStyle(lineWidth: 16, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(shouldReduceMotion ? nil : .easeOut(duration: 1.0).delay(0.1), value: showScores)

            VStack {
                Text(AppLocalizer.format("%d%%", Int(score.overallScore * 100)))
                    .font(.system(size: 44, weight: .bold))
                Text("Composite Index")
                    .font(.headline)
                    .foregroundColor(.secondary)
            }
        }
        .frame(width: 210, height: 210)
        .scaleEffect(showScores ? 1 : 0.72)
        .animation(
            shouldReduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.78).delay(0.08),
            value: showScores
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Composite cognitive index")
        .accessibilityValue(AppLocalizer.format("%d percent", Int(score.overallScore * 100)))
    }

    private var domainIndexesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Domain Cognitive Indexes")
                .font(.headline)
                .foregroundStyle(.secondary)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
                ForEach(indexSnapshots) { snapshot in
                    DomainIndexCard(snapshot: snapshot)
                }
            }

            Text("Weighted over last 7 sessions • z-score relative to your baseline")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func messageCard(score: CognitiveScore) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(score.scoreCategory)
                .font(.headline)
                .foregroundColor(appTheme.accentColor)
            Text(score.encouragingMessage)
                .font(.body)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(borderColor, lineWidth: borderWidth)
        )
    }

    private var stabilityCard: some View {
        let stabilityPercent = Int(progressManager.cognitiveStabilityScore * 100)

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Cognitive Stability Score")
                    .font(.headline)
                Spacer()
                Text("\(stabilityPercent)%")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(appTheme.accentColor)
            }

            if progressManager.isBaselinePhase {
                Text(
                    AppLocalizer.format(
                        "Baseline phase in progress (%d/5 sessions).",
                        progressManager.baselineSessionsCompleted
                    )
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
            } else if let delta = progressManager.overallChangeFromBaseline {
                Text(delta >= 0 ? "Change from baseline: +\(Int(delta * 100))%" : "Change from baseline: \(Int(delta * 100))%")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(borderColor, lineWidth: borderWidth)
        )
    }

    private var streakCard: some View {
        HStack {
            Image(systemName: "flame.fill")
                .font(.title2)
                .foregroundStyle(.orange)
            Text(AppLocalizer.format("Streak: %d days", progressManager.currentStreak))
                .font(.headline)
            Spacer()
        }
        .padding(18)
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(borderColor, lineWidth: borderWidth)
        )
    }

    private func attentionMetricsCard(score: CognitiveScore) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Response Time Analysis", systemImage: "stopwatch")
                .font(.headline)
                .foregroundStyle(appTheme.accentColor)

            if let mean = score.responseTimeMean {
                metricRow(
                    label: "Mean RT",
                    value: AppLocalizer.format("%.2fs", mean)
                )
            }

            if let sd = score.responseTimeVariability {
                metricRow(
                    label: "RT Variability (SD)",
                    value: AppLocalizer.format("±%.2fs", sd)
                )
            }

            if let cv = score.responseTimeCoefficientOfVariation {
                let cvLabel = cv < 0.3 ? "Low" : cv < 0.5 ? "Moderate" : "High"
                let cvColor: Color = cv < 0.3 ? appTheme.accentColor : cv < 0.5 ? .orange : .red
                HStack {
                    Text("Consistency (CV)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(cvLabel)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(cvColor)
                }
            }

            if let sc = score.switchCost {
                metricRow(
                    label: "Rule Switch Cost",
                    value: AppLocalizer.format("%.2fs", sc)
                )
            }

            if let fi = score.fatigueIndex {
                Divider()
                let stamLabel = fi > 0.05 ? "Warmed Up" : fi < -0.05 ? "Fatigue Detected" : "Held Steady"
                let stamColor: Color = fi > 0.05 ? appTheme.accentColor : fi < -0.05 ? .orange : .secondary
                HStack {
                    Text("Focus Stamina")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(stamLabel)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(stamColor)
                }
            }
        }
        .padding(18)
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(borderColor, lineWidth: borderWidth)
        )
    }

    private func metricRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.semibold))
        }
    }

    private func revealScores() {
        DispatchQueue.main.async {
            withAnimation(shouldReduceMotion ? nil : .easeOut(duration: 0.5)) {
                showScores = true
            }
        }
    }
}

private struct DomainIndexCard: View {
    @Environment(\.appTheme) private var appTheme
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false

    let snapshot: DomainIndexSnapshot

    private var cardColor: Color {
        highContrastEnabled ? Color(.systemBackground) : appTheme.secondaryGroupedBackground
    }

    private var borderColor: Color {
        highContrastEnabled ? Color.primary.opacity(0.7) : appTheme.separatorColor
    }

    private var borderWidth: CGFloat { highContrastEnabled ? 1.5 : 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(snapshot.domain.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text("\(Int(snapshot.weightedAverage * 100))%")
                .font(.title3.bold())
            HStack(spacing: 6) {
                Image(systemName: snapshot.trend.symbol)
                    .font(.caption.bold())
                    .foregroundStyle(appTheme.accentColor)
                Text(snapshot.trend.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text(AppLocalizer.format("z-score %.2f", snapshot.zScore))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(borderColor, lineWidth: borderWidth)
        )
    }
}

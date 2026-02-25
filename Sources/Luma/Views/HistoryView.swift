import SwiftUI
import Charts
//yessir almost there 2/6 :B
struct HistoryView: View {
    @Environment(\.appTheme) private var appTheme
    @EnvironmentObject var progressManager: ProgressManager
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false
    @AppStorage(AppSettingsKeys.simplifiedModeEnabled) private var simplifiedModeEnabled = false

    private var sortedHistory: [CognitiveScore] {
        progressManager.history.sorted { $0.date < $1.date }
    }

    private var sessionsNewestFirst: [CognitiveScore] {
        Array(sortedHistory.reversed())
    }

    private var cardColor: Color {
        highContrastEnabled ? Color(.systemBackground) : appTheme.secondaryGroupedBackground
    }

    private var borderColor: Color {
        highContrastEnabled ? Color.primary.opacity(0.7) : appTheme.separatorColor
    }

    private var borderWidth: CGFloat { highContrastEnabled ? 1.5 : 1 }

    var body: some View {
        // man charts are hard to make 
        // hope this looks okay on small screens
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                if sortedHistory.isEmpty {
                    emptyState
                } else {
                    if !simplifiedModeEnabled {
                        summarySection
                        progressChart
                    }
                    sessionsList
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 36)
            .centeredContentWidth()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Longitudinal Trends")
                .font(.largeTitle.bold())
            Text("Weekly and monthly wellness trends from your on-device history.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "chart.xyaxis.line")
                .font(.system(size: 42))
                .foregroundStyle(appTheme.accentColor.opacity(0.7))
            Text("No sessions yet")
                .font(.headline)
            Text("Complete your first session to start baseline modeling and trend tracking.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(32)
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(borderColor, lineWidth: borderWidth)
        }
    }

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Wellness Summary")
                .font(.headline)
                .foregroundStyle(.secondary)

            let weekly = progressManager.weeklySummary
            let monthly = progressManager.monthlySummary
            let stability = progressManager.cognitiveStabilityScore
            let improvement = progressManager.improvementRatePerWeek

            HStack(spacing: 10) {
                LongitudinalCard(
                    title: weekly?.title ?? "Weekly Summary",
                    primary: weekly.map { "\(Int($0.averageIndex * 100))%" } ?? "—",
                    secondary: weekly.map { "\($0.sessions) sessions" } ?? "No data",
                    delta: weekly?.changeFromBaseline
                )
                LongitudinalCard(
                    title: monthly?.title ?? "Monthly Summary",
                    primary: monthly.map { "\(Int($0.averageIndex * 100))%" } ?? "—",
                    secondary: monthly.map { "\($0.sessions) sessions" } ?? "No data",
                    delta: monthly?.changeFromBaseline
                )
            }

            HStack(spacing: 10) {
                LongitudinalCard(
                    title: "Cognitive Stability",
                    primary: "\(Int(stability * 100))%",
                    secondary: progressManager.isBaselinePhase
                        ? AppLocalizer.format("Baseline %d/5", progressManager.baselineSessionsCompleted)
                        : "Across recent sessions",
                    delta: nil
                )
                LongitudinalCard(
                    title: "Improvement Rate",
                    primary: improvement.map { String(format: "%+.1f%%", $0 * 100) } ?? "—",
                    secondary: "per week",
                    delta: progressManager.overallChangeFromBaseline
                )
            }
        }
    }

    private var progressChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Composite Index Trend")
                .font(.headline)
                .foregroundStyle(.secondary)

            Chart {
                ForEach(Array(sortedHistory.enumerated()), id: \.element.id) { index, score in
                    LineMark(
                        x: .value("Session", index + 1),
                        y: .value("Composite Index", score.overallScore * 100)
                    )
                    .foregroundStyle(appTheme.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))

                    PointMark(
                        x: .value("Session", index + 1),
                        y: .value("Composite Index", score.overallScore * 100)
                    )
                    .foregroundStyle(appTheme.accentColor)
                    .symbolSize(22)
                }
            }
            .chartYScale(domain: 0...100)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(values: [0, 50, 100]) {
                    AxisGridLine()
                    AxisValueLabel()
                }
            }
            .frame(height: 170)
        }
        .padding(16)
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(borderColor, lineWidth: borderWidth)
        }
    }

    private var sessionsList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Recent Sessions")
                .font(.headline)
                .foregroundStyle(.secondary)

            ForEach(sessionsNewestFirst) { score in
                SessionHistoryRow(
                    score: score,
                    cardColor: cardColor,
                    borderColor: borderColor,
                    borderWidth: borderWidth
                )
            }
        }
    }
}

private struct LongitudinalCard: View {
    @Environment(\.appTheme) private var appTheme
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false

    let title: String
    let primary: String
    let secondary: String
    let delta: Double?

    private var cardColor: Color {
        highContrastEnabled ? Color(.systemBackground) : appTheme.secondaryGroupedBackground
    }

    private var borderColor: Color {
        highContrastEnabled ? Color.primary.opacity(0.7) : appTheme.separatorColor
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(LocalizedStringKey(title))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(primary)
                .font(.headline.bold())
            Text(secondary)
                .font(.caption)
                .foregroundStyle(.secondary)
            if let delta {
                Text(delta >= 0 ? String(format: "+%.1f%% vs baseline", delta * 100) : String(format: "%.1f%% vs baseline", delta * 100))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(delta >= 0 ? Color.forestGreen : .orange)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(borderColor, lineWidth: 1)
        }
    }
}

private struct SessionHistoryRow: View {
    let score: CognitiveScore
    let cardColor: Color
    let borderColor: Color
    let borderWidth: CGFloat

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    private var sessionDurationText: String? {
        let duration = score.sessionDuration ?? score.exerciseDurations?.map(\.seconds).reduce(0, +)
        guard let duration, duration > 0 else { return nil }
        return AppLocalizer.format("Session %@", formatDuration(duration))
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(score.scoreCategory)
                    .font(.subheadline.weight(.semibold))
                Text(Self.dateFormatter.string(from: score.date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let sessionDurationText {
                    Text(sessionDurationText)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Text("Composite \(Int(score.overallScore * 100))%")
                .font(.headline.bold())
                .foregroundStyle(scoreColor)
        }
        .padding(14)
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(borderColor, lineWidth: borderWidth)
        }
    }

    private var scoreColor: Color {
        switch score.overallScore {
        case 0.8...1.0: return .forestGreen
        case 0.5..<0.8: return .orange
        default: return .red
        }
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let rounded = max(0, Int(seconds.rounded()))
        let hours = rounded / 3600
        let minutes = (rounded % 3600) / 60
        let remainingSeconds = rounded % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, remainingSeconds)
        }
        return String(format: "%d:%02d", minutes, remainingSeconds)
    }
}

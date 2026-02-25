import SwiftUI
import UserNotifications

enum CognitiveDomain {
    case memory
    case focus
    case language
}

enum DifficultyTier: Int {
    case gentle = 0
    case steady = 1
    case challenge = 2

    var title: String {
        switch self {
        case .gentle:
            return AppLocalizer.text("Gentle")
        case .steady:
            return AppLocalizer.text("Steady")
        case .challenge:
            return AppLocalizer.text("Challenge")
        }
    }
}

struct SessionDifficultyProfile {
    let memory: DifficultyTier
    let focus: DifficultyTier
    let language: DifficultyTier
}

enum DomainTrendDirection {
    case improving
    case stable
    case declining

    var title: String {
        switch self {
        case .improving:
            return AppLocalizer.text("Improving")
        case .stable:
            return AppLocalizer.text("Stable")
        case .declining:
            return AppLocalizer.text("Declining")
        }
    }

    var symbol: String {
        switch self {
        case .improving:
            return "arrow.up.right"
        case .stable:
            return "arrow.left.and.right"
        case .declining:
            return "arrow.down.right"
        }
    }
}

struct DomainIndexSnapshot: Identifiable {
    let domain: CognitiveIndexDomain
    let weightedAverage: Double
    let zScore: Double
    let trend: DomainTrendDirection

    var id: String { domain.id }
}

struct LongitudinalSummary {
    let title: String
    let sessions: Int
    let averageIndex: Double
    let changeFromBaseline: Double
}

class ProgressManager: ObservableObject {
    @Published var history: [CognitiveScore] = []
    @Published var currentStreak: Int = 0
    @Published var longestStreak: Int = 0
    @Published private(set) var todaySessionCount: Int = 0
    @Published private(set) var todayBestScore: Double = 0

    private let scoresKey = "Luma_Scores"
    private let lastPlayedDateKey = "Luma_LastPlayedDate"
    private let streakKey = "Luma_CurrentStreak"
    private let longestStreakKey = "Luma_LongestStreak"
    private let dailyProgressDateKey = "Luma_DailyProgressDate"
    private let todaySessionCountKey = "Luma_TodaySessionCount"
    private let todayBestScoreKey = "Luma_TodayBestScore"
    private let calendar = Calendar.current

    private let baselineWindow = 5
    private let rollingWindow = 7
    private let maxHistorySessions = 120

    var hasPlayedToday: Bool {
        guard let lastPlayedDate = UserDefaults.standard.object(forKey: lastPlayedDateKey) as? Date else {
            return false
        }
        let today = calendar.startOfDay(for: Date())
        let lastPlayedDay = calendar.startOfDay(for: lastPlayedDate)
        return calendar.isDate(lastPlayedDay, inSameDayAs: today)
    }

    private var chronologicalHistory: [CognitiveScore] {
        history.sorted { $0.date < $1.date }
    }

    var baselineSessionsCompleted: Int {
        min(chronologicalHistory.count, baselineWindow)
    }

    var isBaselinePhase: Bool {
        baselineSessionsCompleted < baselineWindow
    }

    var recentAverage: CognitiveScore? {
        let recent = Array(chronologicalHistory.suffix(5))
        guard !recent.isEmpty else { return nil }

        let memory = recent.map(\.memoryScore).reduce(0, +) / Double(recent.count)
        let attention = recent.map(\.attentionScore).reduce(0, +) / Double(recent.count)
        let language = recent.map(\.languageScore).reduce(0, +) / Double(recent.count)
        let flexibility = recent.map(\.resolvedFlexibilityScore).reduce(0, +) / Double(recent.count)
        return CognitiveScore(
            memoryScore: memory,
            attentionScore: attention,
            languageScore: language,
            flexibilityScore: flexibility,
            date: Date()
        )
    }

    var weakestArea: String {
        guard let avg = recentAverage else { return AppLocalizer.text("all areas") }
        let areas: [(domain: CognitiveIndexDomain, score: Double)] = [
            (.memory, avg.memoryScore),
            (.attention, avg.attentionScore),
            (.language, avg.languageScore),
            (.flexibility, avg.resolvedFlexibilityScore)
        ]
        let weakest = areas.min { $0.score < $1.score }?.domain ?? .memory
        return domainDisplayName(weakest)
    }

    var strongestArea: String {
        guard let avg = recentAverage else { return AppLocalizer.text("all areas") }
        let areas: [(domain: CognitiveIndexDomain, score: Double)] = [
            (.memory, avg.memoryScore),
            (.attention, avg.attentionScore),
            (.language, avg.languageScore),
            (.flexibility, avg.resolvedFlexibilityScore)
        ]
        let strongest = areas.max { $0.score < $1.score }?.domain ?? .memory
        return domainDisplayName(strongest)
    }

    var adaptiveInsight: String {
        guard history.count >= 3 else {
            return AppLocalizer.text("Complete a few sessions to unlock personalized insights.")
        }

        guard !isBaselinePhase else {
            let done = baselineSessionsCompleted
            return AppLocalizer.format(
                "Baseline phase in progress (%d/%d). Keep going for personalized calibration.",
                done,
                baselineWindow
            )
        }

        let delta = overallChangeFromBaseline ?? 0
        if delta >= 0.08 {
            return AppLocalizer.format(
                "%@ is your strongest domain. Trend is improving versus baseline.",
                strongestArea
            )
        }
        if delta <= -0.05 {
            return AppLocalizer.format(
                "%@ is trending lower than baseline. The adaptive interface will keep tasks comfortable.",
                weakestArea
            )
        }
        return AppLocalizer.text("Performance is stable versus baseline. Consistency supports long-term cognitive resilience.")
    }

    var domainIndexes: [DomainIndexSnapshot] {
        CognitiveIndexDomain.allCases.compactMap { domain in
            guard let weighted = weightedRollingAverage(for: domain) else { return nil }
            let z = zScore(for: domain, value: weighted)
            let trend = trendDirection(for: domain)
            return DomainIndexSnapshot(
                domain: domain,
                weightedAverage: weighted,
                zScore: z,
                trend: trend
            )
        }
    }

    var cognitiveStabilityScore: Double {
        let recent = Array(chronologicalHistory.suffix(12))
        guard recent.count >= 2 else { return 1 }
        let values = recent.map(\.overallScore)
        let sd = standardDeviation(values)
        return clamp(1 - (sd / 0.25))
    }

    var weeklySummary: LongitudinalSummary? {
        periodSummary(days: 7, title: "Weekly Summary")
    }

    var monthlySummary: LongitudinalSummary? {
        periodSummary(days: 30, title: "Monthly Summary")
    }

    var overallChangeFromBaseline: Double? {
        guard let latest = latestWeightedComposite, let baseline = baselineComposite else { return nil }
        return latest - baseline
    }

    var improvementRatePerWeek: Double? {
        guard let baseline = baselineComposite, let latest = latestWeightedComposite else { return nil }
        let sessions = max(chronologicalHistory.count - 1, 1)
        let estimatedWeeks = max(Double(sessions) / 7.0, 1.0)
        return (latest - baseline) / estimatedWeeks
    }

    var difficultyProfile: SessionDifficultyProfile {
        SessionDifficultyProfile(
            memory: difficultyTier(for: .memory),
            focus: difficultyTier(for: .focus),
            language: difficultyTier(for: .language)
        )
    }

    func difficultyTier(for domain: CognitiveDomain) -> DifficultyTier {
        let indexDomain = indexDomain(for: domain)
        let current = weightedRollingAverage(for: indexDomain) ?? 0.5

        guard let baselineMean = baselineMean(for: indexDomain) else {
            return chronologicalHistory.count < 2 ? .gentle : .steady
        }

        let challengeCutoff = baselineMean + 0.08
        let gentleCutoff = baselineMean - 0.05

        if current >= challengeCutoff {
            return .challenge
        }
        if current < gentleCutoff {
            return .gentle
        }
        return .steady
    }

    init() {
        loadData()
        requestNotificationPermission()
    }

    func loadData() {
        if let data = UserDefaults.standard.data(forKey: scoresKey),
           let decoded = try? JSONDecoder().decode([CognitiveScore].self, from: data) {
            history = decoded.sorted { $0.date < $1.date }
        }

        currentStreak = UserDefaults.standard.integer(forKey: streakKey)
        longestStreak = UserDefaults.standard.integer(forKey: longestStreakKey)
        loadDailyProgress()
        refreshDailyProgressIfNeeded()
        updateStreak()
    }

    func saveScore(_ score: CognitiveScore) {
        // ok lets save this before I forget
        // this part is acualy realy important for the graph thingy
        refreshDailyProgressIfNeeded()

        history.append(score)
        history.sort { $0.date < $1.date }
        if history.count > maxHistorySessions {
            history.removeFirst(history.count - maxHistorySessions)
        }

        if let encoded = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(encoded, forKey: scoresKey)
        }

        updateStreakOnSessionComplete()
        updateDailyProgress(with: score)
        applyAdaptiveInterface(after: score)
    }

    @discardableResult
    private func updateStreakOnSessionComplete() -> Bool {
        let today = calendar.startOfDay(for: Date())
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return false }

        let lastPlayedDate = UserDefaults.standard.object(forKey: lastPlayedDateKey) as? Date
        let lastPlayedDay = lastPlayedDate.map { calendar.startOfDay(for: $0) }

        if let lastPlayedDay, calendar.isDate(lastPlayedDay, inSameDayAs: today) {
            return false
        }

        if let lastPlayedDay, calendar.isDate(lastPlayedDay, inSameDayAs: yesterday) {
            currentStreak += 1
        } else {
            currentStreak = 1
        }

        longestStreak = max(longestStreak, currentStreak)
        UserDefaults.standard.set(currentStreak, forKey: streakKey)
        UserDefaults.standard.set(longestStreak, forKey: longestStreakKey)
        UserDefaults.standard.set(today, forKey: lastPlayedDateKey)
        return true
    }

    private func updateStreak() {
        guard let lastPlayedDate = UserDefaults.standard.object(forKey: lastPlayedDateKey) as? Date else {
            currentStreak = 0
            UserDefaults.standard.set(currentStreak, forKey: streakKey)
            return
        }

        let today = calendar.startOfDay(for: Date())
        let lastPlayedDay = calendar.startOfDay(for: lastPlayedDate)
        let daysSinceLastPlay = calendar.dateComponents([.day], from: lastPlayedDay, to: today).day ?? 0

        if daysSinceLastPlay <= 1 {
            return
        }

        currentStreak = 0
        UserDefaults.standard.set(currentStreak, forKey: streakKey)
    }

    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
            if granted {
                self.scheduleDailyReminder()
            }
        }
    }

    func scheduleDailyReminder() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()

        let content = UNMutableNotificationContent()
        content.title = AppLocalizer.text("Luma")
        content.body = AppLocalizer.text("Time for your Luma session.")
        content.sound = .default

        var dateComponents = DateComponents()
        dateComponents.hour = 10
        dateComponents.minute = 0

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(identifier: "dailyReminder", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    func clearAllData() {
        UserDefaults.standard.removeObject(forKey: scoresKey)
        UserDefaults.standard.removeObject(forKey: lastPlayedDateKey)
        UserDefaults.standard.removeObject(forKey: streakKey)
        UserDefaults.standard.removeObject(forKey: longestStreakKey)
        UserDefaults.standard.removeObject(forKey: dailyProgressDateKey)
        UserDefaults.standard.removeObject(forKey: todaySessionCountKey)
        UserDefaults.standard.removeObject(forKey: todayBestScoreKey)
        UserDefaults.standard.removeObject(forKey: AppSettingsKeys.adaptiveTimeWindowBonusSeconds)
        UserDefaults.standard.removeObject(forKey: AppSettingsKeys.adaptiveSessionExerciseCount)

        history = []
        currentStreak = 0
        longestStreak = 0
        todaySessionCount = 0
        todayBestScore = 0
    }

    private func updateDailyProgress(with score: CognitiveScore) {
        todaySessionCount += 1
        todayBestScore = max(todayBestScore, score.overallScore)
        persistDailyProgress()
    }

    private func refreshDailyProgressIfNeeded() {
        let today = calendar.startOfDay(for: Date())
        guard let storedDate = UserDefaults.standard.object(forKey: dailyProgressDateKey) as? Date else {
            UserDefaults.standard.set(today, forKey: dailyProgressDateKey)
            return
        }

        if calendar.isDate(storedDate, inSameDayAs: today) {
            return
        }

        todaySessionCount = 0
        todayBestScore = 0
        persistDailyProgress()
    }

    private func loadDailyProgress() {
        todaySessionCount = UserDefaults.standard.integer(forKey: todaySessionCountKey)
        todayBestScore = UserDefaults.standard.double(forKey: todayBestScoreKey)
    }

    private func persistDailyProgress() {
        let today = calendar.startOfDay(for: Date())
        UserDefaults.standard.set(today, forKey: dailyProgressDateKey)
        UserDefaults.standard.set(todaySessionCount, forKey: todaySessionCountKey)
        UserDefaults.standard.set(todayBestScore, forKey: todayBestScoreKey)
    }

    private func weightedRollingAverage(for domain: CognitiveIndexDomain) -> Double? {
        let recent = Array(chronologicalHistory.suffix(rollingWindow))
        guard !recent.isEmpty else { return nil }

        let weights = (1...recent.count).map(Double.init)
        let totalWeight = weights.reduce(0, +)
        let weightedTotal = zip(recent, weights).reduce(0.0) { partialResult, item in
            let value = item.0.domainScore(for: domain)
            return partialResult + (value * item.1)
        }
        return weightedTotal / totalWeight
    }

    private var baselineHistory: [CognitiveScore] {
        Array(chronologicalHistory.prefix(baselineWindow))
    }

    private func baselineMean(for domain: CognitiveIndexDomain) -> Double? {
        let baseline = baselineHistory
        guard baseline.count >= 3 else { return nil }
        let values = baseline.map { $0.domainScore(for: domain) }
        return values.reduce(0, +) / Double(values.count)
    }

    private func baselineStdDev(for domain: CognitiveIndexDomain) -> Double? {
        let baseline = baselineHistory
        guard baseline.count >= 3 else { return nil }
        let values = baseline.map { $0.domainScore(for: domain) }
        return standardDeviation(values)
    }

    private func zScore(for domain: CognitiveIndexDomain, value: Double) -> Double {
        guard let mean = baselineMean(for: domain), let sd = baselineStdDev(for: domain), sd > 0.0001 else {
            return 0
        }
        return (value - mean) / sd
    }

    private func trendDirection(for domain: CognitiveIndexDomain) -> DomainTrendDirection {
        let recent = Array(chronologicalHistory.suffix(6))
        guard recent.count >= 4 else { return .stable }

        let split = recent.count / 2
        let older = Array(recent.prefix(split))
        let newer = Array(recent.suffix(recent.count - split))

        let olderAvg = older.map { $0.domainScore(for: domain) }.reduce(0, +) / Double(older.count)
        let newerAvg = newer.map { $0.domainScore(for: domain) }.reduce(0, +) / Double(newer.count)
        let delta = newerAvg - olderAvg

        if delta > 0.03 { return .improving }
        if delta < -0.03 { return .declining }
        return .stable
    }

    private var baselineComposite: Double? {
        let baseline = baselineHistory
        guard baseline.count >= 3 else { return nil }
        return baseline.map(\.overallScore).reduce(0, +) / Double(baseline.count)
    }

    private var latestWeightedComposite: Double? {
        let recent = Array(chronologicalHistory.suffix(rollingWindow))
        guard !recent.isEmpty else { return nil }

        let weights = (1...recent.count).map(Double.init)
        let totalWeight = weights.reduce(0, +)
        let weightedTotal = zip(recent, weights).reduce(0.0) { partialResult, item in
            partialResult + (item.0.overallScore * item.1)
        }
        return weightedTotal / totalWeight
    }

    private func periodSummary(days: Int, title: String) -> LongitudinalSummary? {
        guard let startDate = calendar.date(byAdding: .day, value: -days, to: Date()) else { return nil }
        let scores = chronologicalHistory.filter { $0.date >= startDate }
        guard !scores.isEmpty else { return nil }

        let avg = scores.map(\.overallScore).reduce(0, +) / Double(scores.count)
        let baseline = baselineComposite ?? avg
        return LongitudinalSummary(
            title: AppLocalizer.text(title),
            sessions: scores.count,
            averageIndex: avg,
            changeFromBaseline: avg - baseline
        )
    }

    private func applyAdaptiveInterface(after score: CognitiveScore) {
        let defaults = UserDefaults.standard
        let slowResponses = (score.responseTimeMean ?? 0) > 2.8
        let unstableResponses = (score.responseTimeVariability ?? 0) > 1.1
        let fatigueDetected = detectFatigue(using: score)

        let bonusSeconds = (slowResponses || unstableResponses) ? 1 : 0
        defaults.set(bonusSeconds, forKey: AppSettingsKeys.adaptiveTimeWindowBonusSeconds)

        let recommendedExercises = fatigueDetected ? 4 : 5
        defaults.set(recommendedExercises, forKey: AppSettingsKeys.adaptiveSessionExerciseCount)
    }

    private func detectFatigue(using score: CognitiveScore) -> Bool {
        let sessionDuration = score.sessionDuration ?? 0
        guard sessionDuration > 8 * 60 else { return false }
        guard let baseline = baselineComposite else { return false }
        return score.overallScore < (baseline - 0.08)
    }

    private func domainDisplayName(_ domain: CognitiveIndexDomain) -> String {
        switch domain {
        case .memory:
            return AppLocalizer.text("Memory")
        case .attention:
            return AppLocalizer.text("Attention")
        case .language:
            return AppLocalizer.text("Language")
        case .flexibility:
            return AppLocalizer.text("Flexibility")
        }
    }

    private func indexDomain(for domain: CognitiveDomain) -> CognitiveIndexDomain {
        switch domain {
        case .memory:
            return .memory
        case .focus:
            return .attention
        case .language:
            return .language
        }
    }

    private func standardDeviation(_ values: [Double]) -> Double {
        guard values.count > 1 else { return 0 }
        let mean = values.reduce(0, +) / Double(values.count)
        let variance = values.reduce(0) { partialResult, value in
            let diff = value - mean
            return partialResult + (diff * diff)
        } / Double(values.count)
        return sqrt(variance)
    }

    private func clamp(_ value: Double, min lower: Double = 0, max upper: Double = 1) -> Double {
        Swift.min(Swift.max(value, lower), upper)
    }
}

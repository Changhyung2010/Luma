import SwiftUI

enum GameType {
    case memoryGarden
    case focusFlow
    case wordBridge
    case patternRecall
    case signalSwitch
    case sentenceSense
    case glassFlow
    case complete
}

enum AppRoute: String, Hashable {
    case memory
    case focus
    case language
    case patternRecall
    case signalSwitch
    case sentenceSense
    case glassFlow
    case communication
    case results
}

class GameViewModel: ObservableObject {
    @Published var currentSession = GameSession(startTime: Date())
    @Published var memoryScore: Double = 0
    @Published var attentionScore: Double = 0
    @Published var languageScore: Double = 0
    @Published var sessionComplete: Bool = false
    @Published var finalResult: CognitiveScore?
    @Published var currentGame: GameType = .memoryGarden
    @Published var navigationPath: [AppRoute] = []
    @Published var sessionPlan: [AppRoute] = []

    private var memoryAttempts: [Double] = []
    private var attentionAttempts: [Double] = []
    private var languageAttempts: [Double] = []
    private var activeRoute: AppRoute?
    private var activeRouteStartTime: Date?
    private var routeDurations: [AppRoute: TimeInterval] = [:]
    private var routeDurationOrder: [AppRoute] = []
    private var attentionResponseTimes: [TimeInterval] = []
    private var switchCosts: [TimeInterval] = []
    private var attentionTrialResults: [Bool] = []

    private var targetSessionExerciseCount: Int {
        let stored = UserDefaults.standard.integer(forKey: AppSettingsKeys.adaptiveSessionExerciseCount)
        let value = stored == 0 ? 5 : stored
        return min(max(value, 3), 6)
    }

    func startNewSession() {
        currentSession = GameSession(startTime: Date())
        memoryScore = 0
        attentionScore = 0
        languageScore = 0
        sessionComplete = false
        finalResult = nil
        currentGame = .glassFlow
        sessionPlan = []
        memoryAttempts.removeAll()
        attentionAttempts.removeAll()
        languageAttempts.removeAll()
        activeRoute = nil
        activeRouteStartTime = nil
        routeDurations.removeAll()
        routeDurationOrder.removeAll()
        attentionResponseTimes.removeAll()
        switchCosts.removeAll()
        attentionTrialResults.removeAll()
    }

    private func gameType(for route: AppRoute) -> GameType {
        switch route {
        case .memory:
            return .memoryGarden
        case .focus:
            return .focusFlow
        case .language:
            return .wordBridge
        case .patternRecall:
            return .patternRecall
        case .signalSwitch:
            return .signalSwitch
        case .sentenceSense:
            return .sentenceSense
        case .glassFlow:
            return .glassFlow
        case .communication:
            return .complete
        case .results:
            return .complete
        }
    }

    private func normalized(_ score: Double) -> Double {
        min(max(score, 0), 1)
    }

    private func average(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }

    private func recordMemoryScore(_ score: Double) {
        memoryAttempts.append(normalized(score))
        memoryScore = average(memoryAttempts)
        currentSession.memoryScore = memoryScore
    }

    private func recordAttentionScore(_ score: Double) {
        attentionAttempts.append(normalized(score))
        attentionScore = average(attentionAttempts)
        currentSession.attentionScore = attentionScore
    }

    private func recordLanguageScore(_ score: Double) {
        languageAttempts.append(normalized(score))
        languageScore = average(languageAttempts)
        currentSession.languageScore = languageScore
    }

    func completeMemoryGame(score: Double) {
        recordMemoryScore(score)
    }

    func completeFocusGame(score: Double) {
        recordAttentionScore(score)
    }

    func completeFocusGame(score: Double, responseLatencies: [TimeInterval], trialResults: [Bool] = []) {
        recordAttentionScore(score)
        recordAttentionMetrics(responseLatencies: responseLatencies, switchCost: nil, trialResults: trialResults)
    }

    func completeLanguageGame(score: Double) {
        recordLanguageScore(score)
    }

    func completePatternRecallGame(score: Double) {
        recordMemoryScore(score)
    }

    func completeSignalSwitchGame(score: Double) {
        recordAttentionScore(score)
    }

    func completeSignalSwitchGame(
        score: Double,
        responseLatencies: [TimeInterval],
        switchCost: TimeInterval?,
        trialResults: [Bool] = []
    ) {
        recordAttentionScore(score)
        recordAttentionMetrics(responseLatencies: responseLatencies, switchCost: switchCost, trialResults: trialResults)
    }

    func completeSentenceSenseGame(score: Double) {
        recordLanguageScore(score)
    }

    func completeGlassFlowGame(score: Double) {
        recordAttentionScore(score)
    }
    
    @discardableResult
    func finishSession() -> CognitiveScore {
        let finishedAt = Date()
        if let activeRoute {
            completeRouteTiming(for: activeRoute, at: finishedAt)
        }

        currentSession.endTime = finishedAt
        currentSession.completed = true
        sessionComplete = true

        let durationDetails: [ExerciseDuration] = routeDurationOrder.reduce(into: []) { partialResult, route in
            guard let seconds = routeDurations[route] else { return }
            partialResult.append(ExerciseDuration(route: route.rawValue, seconds: seconds))
        }

        let responseMean = mean(attentionResponseTimes)
        let responseVariability = standardDeviation(attentionResponseTimes)
        let averageSwitchCost = mean(switchCosts)
        let flexibilityScore = estimatedFlexibilityScore(
            attention: attentionScore,
            responseVariability: responseVariability,
            switchCost: averageSwitchCost
        )

        let score = CognitiveScore(
            memoryScore: memoryScore,
            attentionScore: attentionScore,
            languageScore: languageScore,
            flexibilityScore: flexibilityScore,
            date: finishedAt,
            sessionDuration: max(finishedAt.timeIntervalSince(currentSession.startTime), 0),
            exerciseDurations: durationDetails.isEmpty ? nil : durationDetails,
            responseTimeMean: responseMean,
            responseTimeVariability: responseVariability,
            switchCost: averageSwitchCost,
            fatigueIndex: fatigueIndex(from: attentionTrialResults)
        )
        finalResult = score
        return score
    }
    
    func resetSession() {
        startNewSession()
    }

    private func orderedDomains(using progressManager: ProgressManager) -> [CognitiveDomain] {
        guard let avg = progressManager.recentAverage else {
            let baseline: [CognitiveDomain] = [.memory, .focus, .language]
            let dayIndex = (Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0) % baseline.count
            return Array(baseline[dayIndex...] + baseline[..<dayIndex])
        }

        let scores: [(CognitiveDomain, Double)] = [
            (.memory, avg.memoryScore),
            (.focus, avg.attentionScore),
            (.language, avg.languageScore)
        ]
        return scores.sorted { $0.1 < $1.1 }.map(\.0)
    }

    private func adaptiveRoute(for domain: CognitiveDomain, using progressManager: ProgressManager) -> AppRoute {
        let tier = progressManager.difficultyTier(for: domain)
        let useAlternateForSteady = progressManager.history.count % 2 == 1

        switch domain {
        case .memory:
            if tier == .challenge { return .patternRecall }
            if tier == .steady && useAlternateForSteady { return .patternRecall }
            return .memory
        case .focus:
            if tier == .challenge { return .signalSwitch }
            if tier == .steady && useAlternateForSteady { return .signalSwitch }
            return .focus
        case .language:
            if tier == .challenge { return .sentenceSense }
            if tier == .steady && useAlternateForSteady { return .sentenceSense }
            return .language
        }
    }

    private func buildSessionPlan(using progressManager: ProgressManager) -> [AppRoute] {
        var plan: [AppRoute] = [.glassFlow]
        let priorityDomains = orderedDomains(using: progressManager)

        for domain in priorityDomains {
            let route = adaptiveRoute(for: domain, using: progressManager)
            if !plan.contains(route) {
                plan.append(route)
            }
            if plan.count == targetSessionExerciseCount {
                break
            }
        }

        if plan.count < targetSessionExerciseCount {
            let fallback: [AppRoute] = [.memory, .focus, .language, .patternRecall, .signalSwitch, .sentenceSense]
            for route in fallback where !plan.contains(route) {
                plan.append(route)
                if plan.count == targetSessionExerciseCount {
                    break
                }
            }
        }

        return Array(plan.prefix(targetSessionExerciseCount))
    }

    func startSessionFlow(using progressManager: ProgressManager) {
        startNewSession()
        let plan = buildSessionPlan(using: progressManager)
        sessionPlan = plan

        if let firstRoute = plan.first {
            currentGame = gameType(for: firstRoute)
            beginRouteTiming(for: firstRoute)
            navigationPath = [firstRoute]
        } else {
            currentGame = .glassFlow
            sessionPlan = Array([.glassFlow, .memory, .focus, .language, .patternRecall, .signalSwitch, .sentenceSense].prefix(targetSessionExerciseCount))
            beginRouteTiming(for: .glassFlow)
            navigationPath = [.glassFlow]
        }
    }

    func startSessionFlow() {
        startNewSession()
        sessionPlan = Array([.glassFlow, .memory, .focus, .language, .patternRecall, .signalSwitch, .sentenceSense].prefix(targetSessionExerciseCount))
        currentGame = .glassFlow
        beginRouteTiming(for: .glassFlow)
        navigationPath = [.glassFlow]
    }

    func startSingleExercise(route: AppRoute) {
        guard route != .results else { return }
        startNewSession()
        sessionPlan = [route]
        currentGame = gameType(for: route)
        beginRouteTiming(for: route)
        navigationPath = [route]
    }

    func restartSessionFlow(using progressManager: ProgressManager) {
        startSessionFlow(using: progressManager)
    }

    func restartSessionFlow() {
        startSessionFlow()
    }

    func advanceAfterCompleting(route: AppRoute) {
        let checkpoint = Date()
        completeRouteTiming(for: route, at: checkpoint)

        guard let currentIndex = sessionPlan.firstIndex(of: route) else {
            currentGame = .complete
            navigate(to: .results)
            return
        }

        let nextIndex = currentIndex + 1
        if sessionPlan.indices.contains(nextIndex) {
            let nextRoute = sessionPlan[nextIndex]
            currentGame = gameType(for: nextRoute)
            beginRouteTiming(for: nextRoute, at: checkpoint)
            navigate(to: nextRoute)
        } else {
            currentGame = .complete
            navigate(to: .results)
        }
    }

    func returnToHome() {
        navigationPath = []
    }

    func navigate(to route: AppRoute) {
        guard navigationPath.last != route else { return }
        navigationPath.append(route)
    }

    private func beginRouteTiming(for route: AppRoute, at timestamp: Date = Date()) {
        activeRoute = route
        activeRouteStartTime = timestamp
    }

    private func completeRouteTiming(for route: AppRoute, at timestamp: Date = Date()) {
        guard activeRoute == route, let start = activeRouteStartTime else { return }
        let elapsed = max(timestamp.timeIntervalSince(start), 0)
        routeDurations[route, default: 0] += elapsed
        if !routeDurationOrder.contains(route) {
            routeDurationOrder.append(route)
        }
        activeRoute = nil
        activeRouteStartTime = nil
    }

    private func recordAttentionMetrics(
        responseLatencies: [TimeInterval],
        switchCost: TimeInterval?,
        trialResults: [Bool] = []
    ) {
        let cleanLatencies = responseLatencies.filter { $0.isFinite && $0 > 0 }
        attentionResponseTimes.append(contentsOf: cleanLatencies)
        if let switchCost, switchCost.isFinite, switchCost >= 0 {
            switchCosts.append(switchCost)
        }
        attentionTrialResults.append(contentsOf: trialResults)
    }

    private func fatigueIndex(from results: [Bool]) -> Double? {
        guard results.count >= 4 else { return nil }
        let half = results.count / 2
        let firstHalf = results.prefix(half)
        let secondHalf = results.suffix(results.count - half)
        let firstAcc = Double(firstHalf.filter { $0 }.count) / Double(firstHalf.count)
        let secondAcc = Double(secondHalf.filter { $0 }.count) / Double(secondHalf.count)
        return secondAcc - firstAcc
    }

    private func mean(_ values: [TimeInterval]) -> TimeInterval? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    private func standardDeviation(_ values: [TimeInterval]) -> TimeInterval? {
        guard values.count > 1 else { return nil }
        guard let average = mean(values) else { return nil }
        let variance = values.reduce(0) { partialResult, value in
            let delta = value - average
            return partialResult + (delta * delta)
        } / Double(values.count)
        return sqrt(variance)
    }

    private func estimatedFlexibilityScore(
        attention: Double,
        responseVariability: TimeInterval?,
        switchCost: TimeInterval?
    ) -> Double {
        let variabilityPenalty = min(max((responseVariability ?? 0) / 1.2, 0), 1)
        let switchPenalty = min(max((switchCost ?? 0) / 2.0, 0), 1)
        let flexibility = (0.65 * attention) + (0.2 * (1 - variabilityPenalty)) + (0.15 * (1 - switchPenalty))
        return min(max(flexibility, 0), 1)
    }
}

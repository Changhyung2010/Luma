import Foundation

struct ExerciseDuration: Codable, Identifiable, Hashable {
    var route: String
    var seconds: TimeInterval

    var id: String { route }
}

enum CognitiveIndexDomain: String, CaseIterable, Codable, Identifiable {
    case memory
    case attention
    case language
    case flexibility

    var id: String { rawValue }

    var title: String {
        switch self {
        case .memory:
            return AppLocalizer.text("Memory Index")
        case .attention:
            return AppLocalizer.text("Attention Index")
        case .language:
            return AppLocalizer.text("Language Index")
        case .flexibility:
            return AppLocalizer.text("Flexibility Index")
        }
    }
}

struct CognitiveScore: Codable, Identifiable {
    var id = UUID()
    var memoryScore: Double
    var attentionScore: Double
    var languageScore: Double
    var flexibilityScore: Double?
    var date: Date
    var sessionDuration: TimeInterval?
    var exerciseDurations: [ExerciseDuration]?
    var responseTimeMean: TimeInterval?
    var responseTimeVariability: TimeInterval?
    var switchCost: TimeInterval?
    /// secondHalfAccuracy - firstHalfAccuracy across attention trials.
    /// Negative = performance declined (fatigue). Positive = warmed up.
    var fatigueIndex: Double?

    /// Coefficient of variation: responseTimeVariability / responseTimeMean.
    /// Lower is better — indicates consistent response speed.
    var responseTimeCoefficientOfVariation: Double? {
        guard let mean = responseTimeMean, mean > 0,
              let sd = responseTimeVariability else { return nil }
        return sd / mean
    }

    init(
        id: UUID = UUID(),
        memoryScore: Double,
        attentionScore: Double,
        languageScore: Double,
        flexibilityScore: Double? = nil,
        date: Date,
        sessionDuration: TimeInterval? = nil,
        exerciseDurations: [ExerciseDuration]? = nil,
        responseTimeMean: TimeInterval? = nil,
        responseTimeVariability: TimeInterval? = nil,
        switchCost: TimeInterval? = nil,
        fatigueIndex: Double? = nil
    ) {
        self.id = id
        self.memoryScore = memoryScore
        self.attentionScore = attentionScore
        self.languageScore = languageScore
        self.flexibilityScore = flexibilityScore
        self.date = date
        self.sessionDuration = sessionDuration
        self.exerciseDurations = exerciseDurations
        self.responseTimeMean = responseTimeMean
        self.responseTimeVariability = responseTimeVariability
        self.switchCost = switchCost
        self.fatigueIndex = fatigueIndex
    }

    var resolvedFlexibilityScore: Double {
        let fallback = (attentionScore * 0.6) + (languageScore * 0.4)
        return normalized(flexibilityScore ?? fallback)
    }

    func domainScore(for domain: CognitiveIndexDomain) -> Double {
        switch domain {
        case .memory:
            return normalized(memoryScore)
        case .attention:
            return normalized(attentionScore)
        case .language:
            return normalized(languageScore)
        case .flexibility:
            return resolvedFlexibilityScore
        }
    }

    var compositeIndex: Double {
        let values = [
            normalized(memoryScore),
            normalized(attentionScore),
            normalized(languageScore),
            resolvedFlexibilityScore
        ]
        return values.reduce(0, +) / Double(values.count)
    }

    var overallScore: Double {
        compositeIndex
    }

    var scoreCategory: String {
        AppLocalizer.text(scoreCategoryKey)
    }

    private var scoreCategoryKey: String {
        switch compositeIndex {
        case 0.8...1.0: return "Excellent"
        case 0.5..<0.8: return "Good"
        default: return "Keep Practicing"
        }
    }

    var encouragingMessage: String {
        switch scoreCategoryKey {
        case "Excellent":
            return AppLocalizer.text("Excellent Work Today, Keep it up!")
        case "Good":
            return AppLocalizer.text("Great effort! Great job on keeping your brain engaged!")
        default:
            return AppLocalizer.text("You did something great for your brain today. Keep it up!")
        }
    }

    private func normalized(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}

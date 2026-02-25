import SwiftUI

enum UIScaleMode: Int, CaseIterable, Identifiable {
    case normal = 0
    case large = 1
    case extraLarge = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .normal:
            return AppLocalizer.text("Normal")
        case .large:
            return AppLocalizer.text("Large")
        case .extraLarge:
            return AppLocalizer.text("Extra Large")
        }
    }

    var shortTitle: String {
        switch self {
        case .normal:
            return AppLocalizer.text("Normal")
        case .large:
            return AppLocalizer.text("Large")
        case .extraLarge:
            return AppLocalizer.text("XL")
        }
    }

    var description: String {
        switch self {
        case .normal:
            return AppLocalizer.text("Default text and controls.")
        case .large:
            return AppLocalizer.text("Bigger text and controls with balanced spacing.")
        case .extraLarge:
            return AppLocalizer.text("Largest comfortable size with extra readability.")
        }
    }

    var usesExpandedLayout: Bool {
        self == .extraLarge
    }
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case english = "en"
    case spanish = "es"
    case korean = "ko"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .english:
            return AppLocalizer.text("English")
        case .spanish:
            return AppLocalizer.text("Spanish")
        case .korean:
            return AppLocalizer.text("Korean")
        }
    }

    var shortTitle: String {
        switch self {
        case .english:
            return "EN"
        case .spanish:
            return "ES"
        case .korean:
            return "KO"
        }
    }

    var localeIdentifier: String {
        rawValue
    }

    var speechLocaleIdentifier: String {
        switch self {
        case .english:
            return "en-US"
        case .spanish:
            return "es-ES"
        case .korean:
            return "ko-KR"
        }
    }
}

enum AppSettingsKeys {
    static let hasCompletedSetup = "Luma_HasCompletedSetup"
    static let simplifiedModeEnabled = "Luma_SimplifiedModeEnabled"
    static let voiceGuidanceEnabled = "Luma_VoiceGuidanceEnabled"
    static let soundEffectsEnabled = "Luma_SoundEffectsEnabled"
    static let hapticsEnabled = "Luma_HapticsEnabled"
    static let reduceMotionEnabled = "Luma_ReduceMotionEnabled"
    static let largerControlsEnabled = "Luma_LargerControlsEnabled"
    static let uiScaleMode = "Luma_UIScaleMode"
    static let preferredLanguage = "Luma_PreferredLanguage"
    static let highContrastEnabled = "Luma_HighContrastEnabled"
    static let darkModeEnabled = "Luma_DarkModeEnabled"
    static let appTheme = "Luma_AppTheme"
    static let adaptiveTimeWindowBonusSeconds = "Luma_AdaptiveTimeWindowBonusSeconds"
    static let adaptiveSessionExerciseCount = "Luma_AdaptiveSessionExerciseCount"
}

// MARK: - Forest Green Palette
extension Color {
    /// #0a5c36 — primary accent, buttons, interactive elements
    static let forestGreen      = Color(red: 0.039, green: 0.361, blue: 0.212)
    /// #0f5132 — secondary accent
    static let deepForest       = Color(red: 0.059, green: 0.318, blue: 0.196)
    /// #14452f — card surface (dark mode)
    static let darkForest       = Color(red: 0.078, green: 0.271, blue: 0.184)
    /// #18392b — page background (dark mode)
    static let deeperForest     = Color(red: 0.094, green: 0.224, blue: 0.169)
    /// #1d2e28 — deepest background (dark mode)
    static let nearBlackForest  = Color(red: 0.114, green: 0.180, blue: 0.157)
}

enum AppTheme: Int, CaseIterable, Identifiable {
    case modern = 0

    var id: Int { rawValue }

    var accentColor: Color { .forestGreen }

    /// Keep dark mode neutral; reserve green for accents only.
    var groupedBackground: Color {
        Color(UIColor.systemGroupedBackground)
    }

    /// Keep card surfaces neutral in both light and dark appearances.
    var secondaryGroupedBackground: Color {
        Color(UIColor.secondarySystemGroupedBackground)
    }

    var separatorColor: Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor.separator.withAlphaComponent(0.34)
                : UIColor.separator.withAlphaComponent(0.24)
        })
    }
}

private struct AppThemeEnvironmentKey: EnvironmentKey {
    static let defaultValue: AppTheme = .modern
}

extension EnvironmentValues {
    var appTheme: AppTheme {
        get { self[AppThemeEnvironmentKey.self] }
        set { self[AppThemeEnvironmentKey.self] = newValue }
    }
}

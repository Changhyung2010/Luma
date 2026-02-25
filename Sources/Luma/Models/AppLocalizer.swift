import Foundation

enum AppLocalizer {
    private static let tableName = "Localizable"

    static var currentLanguageCode: String {
        let stored = UserDefaults.standard.string(forKey: AppSettingsKeys.preferredLanguage)
        let code = stored ?? AppLanguage.english.rawValue
        return AppLanguage(rawValue: code)?.rawValue ?? AppLanguage.english.rawValue
    }

    static var currentLocale: Locale {
        Locale(identifier: currentLanguageCode)
    }

    static func text(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: key, table: tableName)
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        let template = text(key)
        return String(format: template, locale: currentLocale, arguments: arguments)
    }

    private static var bundle: Bundle {
        if let path = Bundle.main.path(forResource: currentLanguageCode, ofType: "lproj"),
           let languageBundle = Bundle(path: path) {
            return languageBundle
        }
        return .main
    }
}

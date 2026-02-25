import Foundation

struct ReflectionEntry: Identifiable {
    let id: String   // "yyyy-MM-dd"
    let date: Date
    let text: String

    var isToday: Bool {
        Calendar.current.isDateInToday(date)
    }
}

final class ReflectionStore: ObservableObject {
    @Published private(set) var entries: [ReflectionEntry] = []

    private let storageKey = "Luma_ReflectionHistory"
    private let legacyKey  = "Luma_DailyReflection"

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        return f
    }()

    init() {
        migrateLegacyEntryIfNeeded()
        reload()
    }

    // MARK: - Public API

    var todayKey: String { Self.dateFormatter.string(from: Date()) }

    func todayText() -> String {
        rawDict()[todayKey] ?? ""
    }

    func save(text: String, dateKey: String? = nil) {
        let key = dateKey ?? todayKey
        var dict = rawDict()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            dict.removeValue(forKey: key)
        } else {
            dict[key] = trimmed
        }
        persist(dict)
        reload()
    }

    func delete(id: String) {
        var dict = rawDict()
        dict.removeValue(forKey: id)
        persist(dict)
        reload()
    }

    // MARK: - Private

    private func migrateLegacyEntryIfNeeded() {
        guard rawDict().isEmpty,
              let legacy = UserDefaults.standard.string(forKey: legacyKey),
              !legacy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return }
        save(text: legacy, dateKey: todayKey)
    }

    private func reload() {
        let dict = rawDict()
        entries = dict.compactMap { key, value in
            guard let date = Self.dateFormatter.date(from: key),
                  !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else { return nil }
            return ReflectionEntry(id: key, date: date, text: value)
        }.sorted { $0.date > $1.date }
    }

    private func rawDict() -> [String: String] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let dict = try? JSONDecoder().decode([String: String].self, from: data)
        else { return [:] }
        return dict
    }

    private func persist(_ dict: [String: String]) {
        if let data = try? JSONEncoder().encode(dict) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}

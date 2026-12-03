import Foundation

/// Общие данные приложения и виджетов (через App Group).
enum AppGroup {
    static let id = "group.ai.broot.dalia"
    /// Общее хранилище. Если App Group недоступна (например, сборка подписана без неё) — обычное.
    static var defaults: UserDefaults { UserDefaults(suiteName: id) ?? .standard }
}

/// Снимок прогресса для виджетов и экрана блокировки. Обновляет приложение.
struct WidgetSnapshot: Codable, Equatable {
    var todayXp: Int = 0
    var goal: Int = 30
    var streak: Int = 0
    var due: Int = 0
    var lessonsDone: Int = 0
    var lessonsTotal: Int = 1
    var levelNumber: Int = 1
    var levelTitle: String = "Основы"
    var levelDone: Int = 0
    var levelTotal: Int = 1
    var nextTitle: String = "Первая буква"
    var nextSubtitle: String = ""
    var wordAr: String = "سَلَام"
    var wordTr: String = "salām"
    var wordRu: String = "мир"
    /// Слова дня на неделю вперёд: номер дня (как на сайте: сутки от 1970 г.) → [арабский, транслит, перевод].
    var words: [String: [String]] = [:]
    var updatedAt: Date = .distantPast

    var goalProgress: Double { goal > 0 ? min(1, Double(todayXp) / Double(goal)) : 0 }
    var goalDone: Bool { todayXp >= goal }

    static func dayIndex(_ date: Date = Date()) -> Int { Int(floor(date.timeIntervalSince1970 / 86_400)) }

    /// Последний день, когда были XP (для серии).
    var lastXpDay: Date = .distantPast

    /// Снимок «на момент date»: в новый день XP обнуляется, серия сгорает после пропущенного дня, слово дня меняется.
    func at(_ date: Date) -> WidgetSnapshot {
        var s = self
        let cal = Calendar.current
        if !cal.isDate(updatedAt, inSameDayAs: date) { s.todayXp = 0 }
        let yesterday = cal.date(byAdding: .day, value: -1, to: date) ?? date
        if !cal.isDate(lastXpDay, inSameDayAs: date) && !cal.isDate(lastXpDay, inSameDayAs: yesterday) { s.streak = 0 }
        if let w = words[String(Self.dayIndex(date))], w.count == 3 {
            s.wordAr = w[0]; s.wordTr = w[1]; s.wordRu = w[2]
        }
        return s
    }

    static let key = "dalia.widgetSnapshot"
    static func load() -> WidgetSnapshot {
        guard let d = AppGroup.defaults.data(forKey: key),
              let s = try? JSONDecoder().decode(WidgetSnapshot.self, from: d) else { return WidgetSnapshot() }
        return s
    }
    func save() {
        if let d = try? JSONEncoder().encode(self) { AppGroup.defaults.set(d, forKey: Self.key) }
    }
    static let preview = WidgetSnapshot(todayXp: 18, goal: 30, streak: 5, due: 7, lessonsDone: 9, lessonsTotal: 34,
                                        levelNumber: 1, levelTitle: "Основы", levelDone: 9, levelTotal: 22,
                                        nextTitle: "Буквы ت и ث", nextSubtitle: "Урок 10 · ~6 мин",
                                        wordAr: "كِتَاب", wordTr: "kitāb", wordRu: "книга", updatedAt: Date())
}

/// Ссылки приложения: виджеты и уведомления открывают нужный экран.
enum DeepLink {
    static let home = URL(string: "dalia://home")!
    static let continueLesson = URL(string: "dalia://continue")!
    static let review = URL(string: "dalia://review")!
    static let quran = URL(string: "dalia://quran")!
    static func word(_ ar: String) -> URL { URL(string: "dalia://dictionary")! }
}

/// Русское склонение по числу: 1 день, 2 дня, 5 дней.
func plural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
    let m10 = n % 10, m100 = n % 100
    if m10 == 1 && m100 != 11 { return one }
    if (2...4).contains(m10) && !(12...14).contains(m100) { return few }
    return many
}

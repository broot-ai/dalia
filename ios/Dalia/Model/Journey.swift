import Foundation

// Путь обучения Dália: 6 уровней, XP-ступени и достижения (как src/lib/journey.ts).
// Всё считается из сохранённого прогресса — отдельно ничего не хранится.

struct JourneyLevel: Identifiable, Hashable {
    let n: Int
    let id: String
    let title: String
    let subtitle: String
    let route: Route
    let done: Int
    let total: Int
    let unit: String
    var id_: String { id }
    var progress: Double { total > 0 ? Double(done) / Double(total) : 0 }
}

struct Achievement: Identifiable { let id: String; let title: String; let desc: String; let got: Bool; let icon: String }

enum Journey {
    static let doneReps = 2
    static let readingTarget = 40

    private static func lessonsOfUnits(_ ids: [String]) -> [String] {
        Catalog.shared.curriculum.units.filter { ids.contains($0.id) }.flatMap { $0.lessons.map(\.id) }
    }
    static let base: [String] = lessonsOfUnits(["u0", "u1", "u2", "u3", "u4"]) + ["l-makharij"]
    static let rules: [String] = lessonsOfUnits(["u5", "u6"])
    static let quranPath = ["qp-1", "qp-2", "qp-3", "qp-4", "qp-5", "qp-6", "qp-7"]

    private static func firstOpen(_ s: AppState, _ ids: [String], _ fallback: Route) -> Route {
        if let id = ids.first(where: { !s.isDone($0) }), Catalog.shared.lessonById[id] != nil { return .lesson(id) }
        return fallback
    }
    private static func count(_ s: AppState, _ ids: [String]) -> Int { ids.filter { s.isDone($0) }.count }
    private static func learned(_ s: AppState, _ prefix: String) -> Int {
        s.srs.filter { $0.key.hasPrefix(prefix) && $0.value.reps >= doneReps }.count
    }

    static func levels(_ s: AppState) -> [JourneyLevel] {
        let c = Catalog.shared
        let gr = c.grammar.lessons.map(\.id), tj = c.tajweed.lessons.map(\.id)
        let readLearned = learned(s, "R:") + learned(s, "S:")
        let w1 = s.isDone("l-words1")
        return [
            JourneyLevel(n: 1, id: "base", title: "Основы", subtitle: "Алфавит, звуки, формы и соединение букв",
                         route: firstOpen(s, base, .alphabet), done: count(s, base), total: base.count, unit: "уроков"),
            JourneyLevel(n: 2, id: "rules", title: "Правила чтения", subtitle: "Сукун, долгота, шадда, танвин, артикль, хамза",
                         route: firstOpen(s, rules, .rules), done: count(s, rules), total: rules.count, unit: "уроков"),
            JourneyLevel(n: 3, id: "reading", title: "Практика чтения", subtitle: "Слоги и слова до автоматизма",
                         route: w1 ? .practice : .lesson("l-words1"),
                         done: min(readingTarget, readLearned + (w1 ? 5 : 0)), total: readingTarget, unit: "слогов и слов"),
            JourneyLevel(n: 4, id: "vocab", title: "Словарный запас", subtitle: "Словарь: выражения, семья, числа, еда, глаголы…",
                         route: .dictionary, done: learned(s, "W:"), total: c.words.count, unit: "слов"),
            JourneyLevel(n: 5, id: "grammar", title: "Грамматика", subtitle: "Нахв и сарф: род, число, предложение, глагол",
                         route: .grammar, done: count(s, gr), total: gr.count, unit: "уроков"),
            JourneyLevel(n: 6, id: "quran", title: "Переход к Корану", subtitle: "Таджвид и «Мой путь к Корану»",
                         route: .quran, done: count(s, tj) + count(s, quranPath), total: tj.count + quranPath.count, unit: "шагов"),
        ]
    }

    /// Текущий уровень — первый, пройденный меньше чем на 80 %.
    static func current(_ s: AppState) -> JourneyLevel {
        let j = levels(s)
        return j.first { Double($0.done) / Double(max(1, $0.total)) < 0.8 } ?? j[j.count - 1]
    }

    // XP-ступени
    static let xpSteps = [0, 100, 250, 500, 900, 1400, 2000, 2800, 3800, 5000, 6500, 8500, 11000, 14000, 18000]
    static func rank(_ xp: Int) -> (rank: Int, from: Int, to: Int, progress: Double) {
        var i = 0
        while i + 1 < xpSteps.count && xp >= xpSteps[i + 1] { i += 1 }
        let from = xpSteps[i]
        let to = i + 1 < xpSteps.count ? xpSteps[i + 1] : from + 5000
        return (i + 1, from, to, min(1, Double(xp - from) / Double(to - from)))
    }

    static func achievements(_ s: AppState) -> [Achievement] {
        let c = Catalog.shared
        let doneLessons = c.allLessons.filter { s.isDone($0.id) }
        let letterSet = Set(doneLessons.flatMap { $0.letters ?? [] })
        let lettersLearned = c.letters.filter { letterSet.contains($0.char) }.count
        let wordsLearned = learned(s, "W:")
        let grDone = count(s, c.grammar.lessons.map(\.id))
        let tjDone = count(s, c.tajweed.lessons.map(\.id))
        let best = s.lessons.values.map(\.best).max() ?? 0
        let st = s.streak
        return [
            Achievement(id: "first", title: "Первый шаг", desc: "Пройти первый урок", got: doneLessons.count >= 1, icon: "checkmark"),
            Achievement(id: "letters7", title: "Семь букв", desc: "Выучить 7 букв", got: lettersLearned >= 7, icon: "character.book.closed"),
            Achievement(id: "alphabet", title: "Весь алфавит", desc: "Выучить все 28 букв", got: lettersLearned >= 28, icon: "character.book.closed.fill"),
            Achievement(id: "rules", title: "Читаю по правилам", desc: "Пройти уровень «Правила чтения»", got: count(s, rules) == rules.count, icon: "text.book.closed"),
            Achievement(id: "perfect", title: "Без ошибок", desc: "Пройти урок на 100 %", got: best >= 100, icon: "star.fill"),
            Achievement(id: "words50", title: "50 слов", desc: "Освоить 50 слов в повторении", got: wordsLearned >= 50, icon: "books.vertical"),
            Achievement(id: "words150", title: "150 слов", desc: "Освоить 150 слов в повторении", got: wordsLearned >= 150, icon: "books.vertical.fill"),
            Achievement(id: "streak3", title: "Три дня подряд", desc: "Заниматься 3 дня подряд", got: st >= 3, icon: "flame"),
            Achievement(id: "streak7", title: "Неделя", desc: "Заниматься 7 дней подряд", got: st >= 7, icon: "flame.fill"),
            Achievement(id: "streak30", title: "Месяц", desc: "Заниматься 30 дней подряд", got: st >= 30, icon: "calendar"),
            Achievement(id: "grammar5", title: "Грамматист", desc: "Пройти 5 уроков грамматики", got: grDone >= 5, icon: "textformat.abc"),
            Achievement(id: "tajweed1", title: "Первый шаг к таджвиду", desc: "Пройти урок таджвида", got: tjDone >= 1, icon: "waveform"),
        ]
    }
}

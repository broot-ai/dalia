import Foundation
import Observation
import WidgetKit

// Прогресс ученика. Формат JSON совпадает с сайтом (ключ dalia.v1), поэтому один аккаунт
// работает и на сайте, и на iPhone: прогресс переносится в обе стороны.

struct Settings: Codable, Equatable {
    var theme = "system"          // system | light | dark | sepia
    var lang = "ru"
    var translit = "ru"           // ru | lat | none
    var arScale: Double = 1
    var dailyGoal = 30
    var rate: Double = 0.8        // скорость учебной озвучки
    var voiceURI: String?         // только для сайта
    var uiSounds = false
    var showTranslation = true
    var reduceMotion = false
    var reciter = "ar.alafasy"
    var ayahRepeat = 1
    var rangeRepeat = 1
    var quranRate: Double = 1
    var autoNext = false

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Settings()
        func get<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { ((try? c.decodeIfPresent(T.self, forKey: k)) ?? nil) ?? def }
        theme = get(.theme, d.theme)
        lang = get(.lang, d.lang)
        translit = get(.translit, d.translit)
        arScale = get(.arScale, d.arScale)
        dailyGoal = get(.dailyGoal, d.dailyGoal)
        rate = get(.rate, d.rate)
        voiceURI = (try? c.decodeIfPresent(String.self, forKey: .voiceURI)) ?? nil
        uiSounds = get(.uiSounds, d.uiSounds)
        showTranslation = get(.showTranslation, d.showTranslation)
        reduceMotion = get(.reduceMotion, d.reduceMotion)
        reciter = get(.reciter, d.reciter)
        ayahRepeat = get(.ayahRepeat, d.ayahRepeat)
        rangeRepeat = get(.rangeRepeat, d.rangeRepeat)
        quranRate = get(.quranRate, d.quranRate)
        autoNext = get(.autoNext, d.autoNext)
    }
}

struct LessonProgress: Codable, Hashable { var done: Bool; var best: Int; var attempts: Int; var completedAt: Double? }
struct Mistake: Codable, Hashable { var key: String; var at: Double; var lessonId: String?; var label: String }
struct DayStat: Codable, Hashable { var xp: Int; var seconds: Int }
struct HistoryItem: Codable, Hashable { var lessonId: String; var at: Double; var score: Int }
struct LastRead: Codable, Hashable { var s: Int; var a: Int; var at: Double }
struct LessonPos: Codable, Hashable { var id: String; var step: Int; var total: Int; var at: Double }

struct AppState: Codable, Equatable {
    var v = 1
    var createdAt: Double = Date.nowMs
    var name = ""
    var settings = Settings()
    var lessons: [String: LessonProgress] = [:]
    var srs: [String: SrsItem] = [:]
    var favorites: [String] = []
    var mistakes: [Mistake] = []
    var xp = 0
    var days: [String: DayStat] = [:]
    var history: [HistoryItem] = []
    var bookmarks: [String] = []
    var favAyat: [String] = []
    var lastRead: LastRead?
    var lessonPos: LessonPos?
    var savedAt: Double = 0

    init() {}
    /// Мягкое чтение: недостающие поля берутся по умолчанию (как migrate() на сайте).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { ((try? c.decodeIfPresent(T.self, forKey: k)) ?? nil) ?? def }
        v = get(.v, 1)
        createdAt = get(.createdAt, Date.nowMs)
        name = get(.name, "")
        settings = get(.settings, Settings())
        lessons = get(.lessons, [:])
        srs = get(.srs, [:])
        favorites = get(.favorites, [])
        mistakes = get(.mistakes, [])
        xp = get(.xp, 0)
        days = get(.days, [:])
        history = get(.history, [])
        bookmarks = get(.bookmarks, [])
        favAyat = get(.favAyat, [])
        lastRead = (try? c.decodeIfPresent(LastRead.self, forKey: .lastRead)) ?? nil
        lessonPos = (try? c.decodeIfPresent(LessonPos.self, forKey: .lessonPos)) ?? nil
        savedAt = get(.savedAt, 0)
    }

    var hasProgress: Bool { xp > 0 || !lessons.isEmpty || !srs.isEmpty }

    static func dayKey(_ d: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    var todayXp: Int { days[Self.dayKey()]?.xp ?? 0 }

    /// Серия дней подряд. Не сгорает, пока сегодняшний день не закончился.
    var streak: Int {
        var n = 0
        var d = Date()
        if (days[Self.dayKey(d)]?.xp ?? 0) == 0 { d = Calendar.current.date(byAdding: .day, value: -1, to: d)! }
        while (days[Self.dayKey(d)]?.xp ?? 0) > 0 {
            n += 1
            d = Calendar.current.date(byAdding: .day, value: -1, to: d)!
        }
        return n
    }
    var lastXpDay: Date? {
        days.filter { $0.value.xp > 0 }.keys.max().flatMap { key -> Date? in
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
            return f.date(from: key)
        }
    }

    func isDone(_ id: String) -> Bool { lessons[id]?.done ?? false }
    var nextLesson: Lesson? { Catalog.shared.allLessons.first { !isDone($0.id) } }
    var learnedLetters: [Letter] {
        var set = Set<String>()
        for l in Catalog.shared.allLessons where isDone(l.id) { (l.letters ?? []).forEach { set.insert($0) } }
        return Catalog.shared.letters.filter { set.contains($0.char) }
    }
    var dueCount: Int { srs.values.filter(\.isDue).count }
    var wordsLearned: Int { srs.filter { $0.key.hasPrefix("W:") && $0.value.reps >= 2 }.count }
    /// Незаконченный урок (продолжаем с того же шага).
    var openLessonPos: LessonPos? {
        guard let p = lessonPos, Catalog.shared.lessonById[p.id] != nil, !isDone(p.id) else { return nil }
        return p
    }
}

@Observable
final class Store {
    static let shared = Store()

    private(set) var state: AppState
    /// Вызывается после каждого изменения (синхронизация с аккаунтом, виджеты, Live Activity).
    @ObservationIgnored var listeners: [(_ remote: Bool) -> Void] = []
    @ObservationIgnored private var saveWork: DispatchWorkItem?

    private static var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("dalia.v1.json")
    }

    init() {
        if let d = try? Data(contentsOf: Self.fileURL), let s = try? JSONDecoder().decode(AppState.self, from: d) {
            state = s
        } else {
            state = AppState()
        }
    }

    // MARK: Изменение и сохранение

    func update(remote: Bool = false, _ fn: (inout AppState) -> Void) {
        var next = state
        fn(&next)
        if !remote { next.savedAt = Date.nowMs }
        state = next
        scheduleSave()
        listeners.forEach { $0(remote) }
    }

    private func scheduleSave() {
        saveWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.saveNow() }
        saveWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: w)
    }
    /// Сохранить сразу (при уходе приложения в фон).
    func saveNow() {
        saveWork?.cancel(); saveWork = nil
        let enc = JSONEncoder()
        if let d = try? enc.encode(state) { try? d.write(to: Self.fileURL, options: .atomic) }
        refreshWidgets()
    }

    // MARK: Действия (как в src/lib/store.ts)

    func addXp(_ n: Int) {
        let t = AppState.dayKey()
        update { s in
            s.xp += n
            let d = s.days[t] ?? DayStat(xp: 0, seconds: 0)
            s.days[t] = DayStat(xp: d.xp + n, seconds: d.seconds)
        }
    }
    func addTime(_ seconds: Int) {
        let t = AppState.dayKey()
        update { s in
            let d = s.days[t] ?? DayStat(xp: 0, seconds: 0)
            s.days[t] = DayStat(xp: d.xp, seconds: d.seconds + seconds)
        }
    }
    func grade(_ key: String, _ q: Int, label: String? = nil, lessonId: String? = nil) {
        update { s in
            s.srs[key] = (s.srs[key] ?? .new()).reviewed(q)
            if q < 3, let label {
                s.mistakes = Array(([Mistake(key: key, at: Date.nowMs, lessonId: lessonId, label: label)] + s.mistakes.filter { $0.key != key }).prefix(200))
            }
            if q >= 4 { s.mistakes = s.mistakes.filter { $0.key != key || Date.nowMs - $0.at < 60_000 } }
        }
    }
    func setLessonPos(_ id: String, step: Int, total: Int) {
        update { s in
            if step > 0 { s.lessonPos = LessonPos(id: id, step: step, total: total, at: Date.nowMs) }
            else if s.lessonPos?.id == id { s.lessonPos = nil }
        }
    }
    func completeLesson(_ id: String, score: Int) {
        update { s in
            let prev = s.lessons[id] ?? LessonProgress(done: false, best: 0, attempts: 0)
            s.lessons[id] = LessonProgress(done: true, best: max(prev.best, score), attempts: prev.attempts + 1, completedAt: Date.nowMs)
            s.history = Array(([HistoryItem(lessonId: id, at: Date.nowMs, score: score)] + s.history).prefix(50))
            if s.lessonPos?.id == id { s.lessonPos = nil }
        }
    }
    func setSettings(_ fn: (inout Settings) -> Void) { update { fn(&$0.settings) } }
    func toggleFavorite(_ id: String) {
        update { s in s.favorites = s.favorites.contains(id) ? s.favorites.filter { $0 != id } : [id] + s.favorites }
    }
    func setName(_ n: String) { update { $0.name = String(n.prefix(40)) } }
    func toggleBookmark(_ ref: String) {
        update { s in s.bookmarks = s.bookmarks.contains(ref) ? s.bookmarks.filter { $0 != ref } : [ref] + s.bookmarks }
    }
    func setLastRead(_ sura: Int, _ ayah: Int) {
        if state.lastRead?.s == sura && state.lastRead?.a == ayah { return }
        update { $0.lastRead = LastRead(s: sura, a: ayah, at: Date.nowMs) }
    }

    /// Прогресс из аккаунта (без изменения времени сохранения).
    @discardableResult
    func applyRemote(_ s: AppState) -> Bool {
        guard s.v == 1 else { return false }
        update(remote: true) { $0 = s }
        return true
    }

    func resetAll() { update { $0 = AppState() } }

    // MARK: Резервная копия (тот же формат, что на сайте)

    func exportData() -> Data {
        struct Wrap: Encodable { let app = "Dália"; let exportedAt: String; let data: AppState }
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? enc.encode(Wrap(exportedAt: ISO8601DateFormatter().string(from: Date()), data: state))) ?? Data()
    }
    func importData(_ data: Data) -> String? {
        struct Wrap: Decodable { let app: String?; let data: AppState? }
        if let w = try? JSONDecoder().decode(Wrap.self, from: data), let s = w.data, w.app == "DALIA" || w.app == "Dália" {
            update { $0 = s }; return nil
        }
        if let s = try? JSONDecoder().decode(AppState.self, from: data), s.v == 1, data.count > 20 {
            update { $0 = s }; return nil
        }
        return "Файл не похож на резервную копию Dália."
    }

    // MARK: Виджеты

    func refreshWidgets() {
        let s = state
        let lvl = Journey.current(s)
        let pos = s.openLessonPos
        let target = pos.flatMap { Catalog.shared.lessonById[$0.id] } ?? s.nextLesson
        var snap = WidgetSnapshot()
        snap.todayXp = s.todayXp
        snap.goal = s.settings.dailyGoal
        snap.streak = s.streak
        snap.due = s.dueCount
        snap.lessonsDone = Catalog.shared.allLessons.filter { s.isDone($0.id) }.count
        snap.lessonsTotal = Catalog.shared.allLessons.count
        snap.levelNumber = lvl.n
        snap.levelTitle = lvl.title
        snap.levelDone = lvl.done
        snap.levelTotal = lvl.total
        snap.nextTitle = target.map { Rich.plain($0.title) } ?? "Программа чтения пройдена"
        if let p = pos { snap.nextSubtitle = "шаг \(p.step + 1) из \(p.total)" }
        else if let t = target { snap.nextSubtitle = "~\(t.minutes) мин" }
        let today = WidgetSnapshot.dayIndex()
        for i in 0..<8 {
            let w = WordOfDay.word(dayIndex: today + i)
            snap.words[String(today + i)] = [w.ar, w.tr, w.ru]
        }
        let w = WordOfDay.word(dayIndex: today)
        snap.wordAr = w.ar; snap.wordTr = w.tr; snap.wordRu = w.ru
        snap.lastXpDay = s.lastXpDay ?? .distantPast
        snap.updatedAt = Date()
        snap.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

enum WordOfDay {
    /// Как на сайте: номер суток от 1970 г. по UTC, слово из словаря без фраз.
    static func word(dayIndex: Int = WidgetSnapshot.dayIndex()) -> Word {
        let pool = Catalog.shared.words.filter { $0.pos != "phr" }
        return pool[((dayIndex % pool.count) + pool.count) % pool.count]
    }
}

import Foundation

// Учебные данные Dália — те же JSON-файлы, что и на сайте (src/data), лежат внутри приложения.
// Всё работает без интернета; из сети загружаются только записи чтецов.

struct Example: Codable, Hashable { let ar: String; let tr: String; let ru: String }

struct Letter: Codable, Identifiable, Hashable {
    let id: String, char: String, nameAr: String, nameRu: String, translit: String, ipa: String, ru: String
    let connects: Bool
    let group: String?
    let makhraj: String, articulation: String, mistakes: String
    let examples: [Example]
}

struct HamzaInfo: Codable {
    struct Seat: Codable, Hashable { let ar: String; let ru: String }
    let char: String, nameAr: String, nameRu: String, translit: String, ipa: String, articulation: String
    let seats: [Seat]
    let examples: [Example]
}

struct SimilarGroup: Codable, Identifiable { let id: String; let letters: [String]; let hint: String }

struct AlphabetData: Codable {
    let letters: [Letter]
    let note: String?
    let hamza: HamzaInfo
    let similarGroups: [SimilarGroup]
}

struct Mark: Codable, Identifiable, Hashable {
    let id: String, mark: String, nameAr: String, nameRu: String, sound: String, ru: String, short: String, explain: String, example: String
}
struct LongVowel: Codable, Identifiable { let id: String, short: String, long: String, tr: String, letter: String, rule: String }
struct Diphthong: Codable, Identifiable { let id: String, ar: String, tr: String, rule: String }
struct VowelsData: Codable { let marks: [Mark]; let long: [LongVowel]; let diphthongs: [Diphthong]; let maddNote: String }

struct ReadingItem: Codable, Hashable { let ar: String; let tr: String; let ru: String? }
struct Card: Codable, Hashable { let title: String; let text: String; let ar: String? }
struct QuizQ: Codable, Hashable { let q: String; let options: [String]; let answer: Int; let explain: String; let ar: String? }

struct Lesson: Codable, Identifiable, Hashable {
    let id: String, title: String, subtitle: String, icon: String
    let minutes: Int
    let kind: String   // intro | letters | vowel | long | rule | article | makharij | words
    let letters: [String]?
    let vowels: [String]?
    let cards: [Card]?
    let reading: [ReadingItem]?
    let quiz: [QuizQ]?
    let rules: [String]?
    let articleType: String?
    let wordCats: [String]?
}
struct Unit: Codable, Identifiable { let id: String, title: String, titleAr: String, track: String; let lessons: [Lesson] }
struct Curriculum: Codable { let methodology: String; let units: [Unit] }

struct VerbForms: Codable, Hashable { let present, presentTr, masdar, masdarTr, imperative, imperativeTr: String }
struct Word: Codable, Identifiable, Hashable {
    let id: String, ar: String, plain: String, tr: String, ru: String, en: String, pos: String, cat: String
    let level: Int
    let status: String
    let plural: String?, root: String?, gender: String?
    let verb: VerbForms?
}
struct VocabLevel: Codable { let id: Int; let name: String; let target: Int }
struct VocabData: Codable {
    let words: [Word]
    let categories: [String: String]
    let pos: [String: String]
    let note: String
    let levels: [VocabLevel]
}

struct Rule: Codable, Identifiable { let id: String, title: String, ar: String, explain: String }
struct ArticleExample: Codable, Hashable { let ar: String, tr: String, ru: String, type: String }
struct ReadingRulesData: Codable { let sunLetters: [String]; let moonLetters: [String]; let rules: [Rule]; let articleExamples: [ArticleExample] }

struct Zone: Codable, Identifiable {
    struct Sub: Codable, Hashable { let ru: String; let letters: [String] }
    let id: String, nameAr: String, nameRu: String
    let letters: [String]
    let explain: String
    let sub: [Sub]?
}
struct MakharijData: Codable { let zones: [Zone]; let note: String }

struct Source: Codable, Identifiable { let id: String, title: String, use: String, license: String; let url: String? }
struct SourcesData: Codable {
    struct Audio: Codable { let current: String; let missing: String }
    let sources: [Source]
    let audio: Audio
}

// Коран
struct SuraMeta: Decodable, Hashable {
    let number: Int, arabic: String, latin: String, ayahs: Int, meccan: Bool
    init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        number = try c.decode(Int.self); arabic = try c.decode(String.self); latin = try c.decode(String.self)
        ayahs = try c.decode(Int.self); meccan = try c.decode(String.self) == "M"
    }
}
struct SuraText: Codable { let bismillah: String?; let ayat: [String]; let ru: [String]; let tr: [String] }
struct QuranData: Decodable {
    let source: [String: String]
    let list: [SuraMeta]
    let suras: [String: SuraText]
    let bismillahTr: String
}
struct FullSura: Codable { let b: String?; let ar: [String]; let ru: [String] }
struct FullQuran: Codable { let suras: [String: FullSura] }

struct TjExample: Codable, Hashable { let rule: String; let s: Int; let a: Int; let frag: String; let note: String }
struct TjLesson: Codable, Identifiable, Hashable {
    let id: String, title: String, titleAr: String, icon: String
    let sections: [Card]
    let examples: [TjExample]?
    let quiz: [QuizQ]?
}
struct TajweedData: Codable { let riwaya: String; let disclaimer: String; let colors: [String: String]; let lessons: [TjLesson] }

struct GrTable: Codable, Hashable { let head: [String]; let rows: [[String]] }
struct GrLesson: Codable, Identifiable, Hashable {
    let id: String, track: String, title: String, titleAr: String, icon: String
    let sections: [Card]
    let table: GrTable?
    let mistakes: [String]?
    let quiz: [QuizQ]
}
struct GrammarData: Codable { let note: String; let lessons: [GrLesson] }

struct QWord: Codable, Identifiable, Hashable { let id: String, ar: String; let s: Int; let a: Int; let tr: String, root: String, ru: String }
struct QWordsData: Codable { let note: String; let words: [QWord] }

struct Reciter: Codable, Identifiable, Hashable {
    let id: String, ru: String, ar: String, style: String, mode: String
    let kbps: Int
    var byAyah: Bool { mode == "ayah" }
}
struct RecitersData: Codable {
    let source: String, sourceUrl: String, termsUrl: String, terms: String
    let `default`: String
    let reciters: [Reciter]
}
struct SuraNamesRu: Codable { let names: [String] }

// MARK: - Загрузка

private func load<T: Decodable>(_ name: String, as: T.Type = T.self) -> T {
    guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
        fatalError("Нет файла данных \(name).json в приложении")
    }
    do {
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
    } catch {
        fatalError("Не удалось прочитать \(name).json: \(error)")
    }
}

/// Все учебные данные. Загружаются один раз при первом обращении.
final class Catalog {
    static let shared = Catalog()

    let alphabet: AlphabetData = load("alphabet")
    let vowels: VowelsData = load("vowels")
    let curriculum: Curriculum = load("lessons")
    let vocab: VocabData = load("vocabulary")
    let readingRules: ReadingRulesData = load("reading-rules")
    let makharij: MakharijData = load("makharij")
    let sources: SourcesData = load("sources")
    let quran: QuranData = load("quran")
    let tajweed: TajweedData = load("tajweed")
    let grammar: GrammarData = load("grammar")
    let qwords: QWordsData = load("quranic-vocabulary")
    let recitersData: RecitersData = load("reciters")
    let suraNamesRu: [String] = load("sura-names-ru", as: SuraNamesRu.self).names

    lazy var letters: [Letter] = alphabet.letters
    lazy var letterByChar: [String: Letter] = Dictionary(uniqueKeysWithValues: letters.map { ($0.char, $0) })
    lazy var letterById: [String: Letter] = Dictionary(uniqueKeysWithValues: letters.map { ($0.id, $0) })
    lazy var markById: [String: Mark] = Dictionary(uniqueKeysWithValues: vowels.marks.map { ($0.id, $0) })
    lazy var allLessons: [Lesson] = curriculum.units.flatMap(\.lessons)
    lazy var lessonById: [String: Lesson] = Dictionary(uniqueKeysWithValues: allLessons.map { ($0.id, $0) })
    lazy var unitOfLesson: [String: Unit] = {
        var d: [String: Unit] = [:]
        for u in curriculum.units { for l in u.lessons { d[l.id] = u } }
        return d
    }()
    lazy var words: [Word] = vocab.words
    lazy var wordById: [String: Word] = Dictionary(uniqueKeysWithValues: words.map { ($0.id, $0) })
    lazy var ruleById: [String: Rule] = Dictionary(uniqueKeysWithValues: readingRules.rules.map { ($0.id, $0) })
    lazy var tjById: [String: TjLesson] = Dictionary(uniqueKeysWithValues: tajweed.lessons.map { ($0.id, $0) })
    lazy var grById: [String: GrLesson] = Dictionary(uniqueKeysWithValues: grammar.lessons.map { ($0.id, $0) })
    lazy var reciters: [Reciter] = recitersData.reciters

    /// Полный текст Корана (114 сур) — 2,7 МБ, читается при первом открытии суры.
    private var fullCache: [String: FullSura]?
    private let fullLock = NSLock()
    func fullQuran() -> [String: FullSura] {
        fullLock.lock(); defer { fullLock.unlock() }
        if let c = fullCache { return c }
        let q: FullQuran = load("quran-text")
        fullCache = q.suras
        return q.suras
    }

    // MARK: Производные

    func reciter(_ id: String?) -> Reciter {
        reciters.first { $0.id == id } ?? reciters.first { $0.id == recitersData.default } ?? reciters[0]
    }
    func suraMeta(_ n: Int) -> SuraMeta? { (1...114).contains(n) ? quran.list[n - 1] : nil }
    func suraTitle(_ n: Int) -> String {
        if n >= 1 && n <= suraNamesRu.count { return suraNamesRu[n - 1] }
        return suraMeta(n)?.latin ?? "Сура \(n)"
    }
    func ayahCount(_ n: Int) -> Int { suraMeta(n)?.ayahs ?? 0 }

    /// Текст суры: у 14 сур пути есть транслитерация, остальные — из полного текста.
    func sura(_ n: Int) -> (bismillah: String?, ayat: [String], ru: [String], tr: [String]?)? {
        if let e = quran.suras[String(n)] { return (e.bismillah, e.ayat, e.ru, e.tr) }
        if let f = fullQuran()[String(n)] { return (f.b, f.ar, f.ru, nil) }
        return nil
    }

    /// Буквы и огласовки, изученные к уроку (включительно), и слова прошлых уроков.
    func knowledgeAt(_ lessonId: String) -> (letters: [String], marks: [String], prevReading: [ReadingItem]) {
        var ls: [String] = [], ms: [String] = [], reading: [ReadingItem] = []
        for l in allLessons {
            for c in l.letters ?? [] where !ls.contains(c) { ls.append(c) }
            for v in l.vowels ?? [] where !ms.contains(v) { ms.append(v) }
            if l.id == lessonId { break }
            reading += l.reading ?? []
        }
        return (ls.filter { letterByChar[$0] != nil }, ms, reading)
    }

    func nextLesson(after id: String) -> Lesson? {
        guard let i = allLessons.firstIndex(where: { $0.id == id }), i + 1 < allLessons.count else { return nil }
        return allLessons[i + 1]
    }

    func tjExamples(sura: Int) -> [TjExample] {
        tajweed.lessons.flatMap { ($0.examples ?? []).filter { $0.s == sura } }
    }

    /// Куда ведёт пройденное занятие и как оно называется.
    func activity(_ id: String) -> (route: Route, title: String) {
        if let l = lessonById[id] { return (.lesson(l.id), l.title) }
        if let g = grById[id] { return (.grammarLesson(g.id), "Грамматика: " + g.title) }
        if let t = tjById[id] { return (.tajweedLesson(t.id), "Таджвид: " + t.title) }
        if id.hasPrefix("qp-") { return (.quranStage(id), "Мой путь к Корану, шаг " + id.dropFirst(3)) }
        return (.learn, id)
    }
}

/// Экраны приложения (для навигации и ссылок).
enum Route: Hashable {
    case learn, alphabet, rules, makharij, makhrajView(Int)
    case letter(String), hamza
    case lesson(String)
    case practice, review(ReviewMode), flashcards, speak
    case dictionary, word(String)
    case quran, sura(Int, ayah: Int? = nil, mode: ReaderMode? = nil), quranStage(String), shortSuras, juz(Int)
    case tajweed, tajweedLesson(String), grammar, grammarLesson(String)
    case progress, settings, account, iconPicker, about, reminders
}

enum ReaderMode: String, Hashable { case hints, memorize }

enum ReviewMode: String, CaseIterable, Hashable, Identifiable {
    case due, mistakes, hard, forgotten, favorites, learned, new, letters
    var id: String { rawValue }
    var title: String {
        switch self {
        case .due: return "Повторить сегодня"
        case .mistakes: return "Мои ошибки"
        case .hard: return "Сложные"
        case .forgotten: return "Забытые"
        case .favorites: return "Избранное"
        case .learned: return "Изученное"
        case .new: return "Новые слова"
        case .letters: return "Буквы"
        }
    }
    var subtitle: String {
        switch self {
        case .due: return "по алгоритму интервалов"
        case .mistakes: return "последние ошибки"
        case .hard: return "часто путаете"
        case .forgotten: return "были выучены, но забылись"
        case .favorites: return "слова со звёздочкой"
        case .learned: return "закрепить выученное"
        case .new: return "10 слов из словаря"
        case .letters: return "изученные буквы"
        }
    }
    var icon: String {
        switch self {
        case .due: return "arrow.triangle.2.circlepath"
        case .mistakes: return "xmark.circle"
        case .hard: return "flame"
        case .forgotten: return "eye.slash"
        case .favorites: return "star"
        case .learned: return "checkmark.seal"
        case .new: return "sparkles"
        case .letters: return "character.book.closed"
        }
    }
}

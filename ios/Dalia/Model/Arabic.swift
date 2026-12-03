import Foundation

// Утилиты арабского письма: огласовки, формы букв, транслитерация (как в src/lib/arabic.ts).

enum Arabic {
    static let zwj = "\u{200D}"

    /// Огласовки, тануины, сукун, шадда, верхний алиф, татвиль.
    static func isHaraka(_ s: Unicode.Scalar) -> Bool {
        (0x064B...0x0652).contains(s.value) || s.value == 0x0670 || s.value == 0x0640
    }
    static func stripHarakat(_ s: String) -> String {
        String(String.UnicodeScalarView(s.unicodeScalars.filter { !isHaraka($0) }))
    }

    /// Позиционные формы. Соединение делает шрифт: ZWJ заставляет выбрать нужную форму.
    static func forms(_ char: String, connects: Bool) -> (isolated: String, initial: String, medial: String, final: String) {
        (char, connects ? char + zwj : char, connects ? zwj + char + zwj : zwj + char, zwj + char)
    }

    /// Делит слово на графемы: буква + её огласовки. Пробелы сохраняются.
    static func graphemes(_ word: String) -> [String] {
        var out: [String] = []
        for s in word.unicodeScalars {
            let isMark = (0x064B...0x0652).contains(s.value) || s.value == 0x0670
            if isMark, !out.isEmpty { out[out.count - 1].unicodeScalars.append(s) }
            else { out.append(String(Character(s))) }
        }
        return out
    }

    static let consLat: [String: String] = [
        "ب": "b", "ت": "t", "ث": "th", "ج": "j", "ح": "ḥ", "خ": "kh", "د": "d", "ذ": "dh", "ر": "r", "ز": "z",
        "س": "s", "ش": "sh", "ص": "ṣ", "ض": "ḍ", "ط": "ṭ", "ظ": "ẓ", "ع": "ʿ", "غ": "gh", "ف": "f", "ق": "q",
        "ك": "k", "ل": "l", "م": "m", "ن": "n", "ه": "h", "و": "w", "ي": "y", "ء": "ʾ",
    ]
    static let markSound: [String: String] = [
        "\u{064E}": "a", "\u{0650}": "i", "\u{064F}": "u", "\u{064B}": "an", "\u{064D}": "in", "\u{064C}": "un", "\u{0652}": "",
    ]

    private static let ruMap: [(String, String)] = [
        ("sh", "ш"), ("kh", "х"), ("gh", "г"), ("th", "с"), ("dh", "з"),
        ("ā", "а̄"), ("ī", "ӣ"), ("ū", "ӯ"), ("aw", "ау"), ("ay", "ай"),
        ("ḥ", "х"), ("ṣ", "с"), ("ḍ", "д"), ("ṭ", "т"), ("ẓ", "з"),
        ("b", "б"), ("t", "т"), ("j", "дж"), ("d", "д"), ("r", "р"), ("z", "з"), ("s", "с"),
        ("f", "ф"), ("q", "к"), ("k", "к"), ("l", "л"), ("m", "м"), ("n", "н"), ("h", "х"),
        ("w", "у"), ("y", "й"), ("a", "а"), ("i", "и"), ("u", "у"), ("A", "А"),
    ]
    /// Приблизительная русская подсказка из латинской транслитерации (только подсказка!).
    static func latToRu(_ tr: String) -> String {
        if tr.hasPrefix("Allāh") { return "Аллах" }
        var s = tr
        for (a, b) in ruMap { s = s.replacingOccurrences(of: a, with: b) }
        // «йа», «йу» → «я», «ю», если дальше нет знака долготы
        s = s.replacingOccurrences(of: "йа(?!\u{0304})", with: "я", options: .regularExpression)
        s = s.replacingOccurrences(of: "йу(?!\u{0304})", with: "ю", options: .regularExpression)
        return s
    }

    static func hint(_ tr: String, mode: String) -> String {
        switch mode {
        case "none": return ""
        case "lat": return tr
        default: return latToRu(tr)
        }
    }

    /// Есть ли в строке арабские буквы (и нет русских).
    static func isArabic(_ s: String) -> Bool {
        let hasAr = s.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }
        let hasRu = s.unicodeScalars.contains { (0x0410...0x044F).contains($0.value) }
        return hasAr && !hasRu
    }
    static func hasArabic(_ s: String) -> Bool { s.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) } }
}

// MARK: - Случайность (с возможностью задать зерно в тестах)

struct RNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64 = UInt64.random(in: 1...UInt64.max)) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

extension Array {
    func shuffledR(_ r: inout RNG) -> [Element] { shuffled(using: &r) }
    func pickR(_ r: inout RNG) -> Element? { isEmpty ? nil : self[Int.random(in: 0..<count, using: &r)] }
    func sampleR(_ n: Int, _ r: inout RNG) -> [Element] { Array(shuffled(using: &r).prefix(n)) }
}

extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}

// MARK: - Интервальное повторение SM-2

struct SrsItem: Codable, Hashable {
    var ef: Double = 2.5
    var interval: Double = 0
    var reps: Int = 0
    var due: Double          // мс с 1970 (как на сайте)
    var lapses: Int = 0
    var correct: Int = 0
    var wrong: Int = 0
    var last: Double = 0

    static func new(_ now: Double = Date.nowMs) -> SrsItem { SrsItem(due: now) }

    func reviewed(_ q: Int, now: Double = Date.nowMs) -> SrsItem {
        var it = self
        it.last = now
        if q < 3 {
            it.reps = 0; it.interval = 0; it.lapses += 1; it.wrong += 1
            it.due = now + 10 * 60_000
        } else {
            it.reps += 1; it.correct += 1
            it.interval = it.reps == 1 ? 1 : it.reps == 2 ? 6 : (it.interval * it.ef).rounded()
            it.due = now + it.interval * 86_400_000
        }
        let d = Double(5 - q)
        it.ef = max(1.3, it.ef + (0.1 - d * (0.08 + d * 0.02)))
        return it
    }

    var isDue: Bool { due <= Date.nowMs }
    var isHard: Bool { ef < 2.0 || lapses >= 3 }
    var isLearned: Bool { reps >= 2 }
    var isForgotten: Bool { lapses > 0 && reps == 0 && correct > 0 }
}

extension Date {
    static var nowMs: Double { Date().timeIntervalSince1970 * 1000 }
    var ms: Double { timeIntervalSince1970 * 1000 }
    init(ms: Double) { self.init(timeIntervalSince1970: ms / 1000) }
}

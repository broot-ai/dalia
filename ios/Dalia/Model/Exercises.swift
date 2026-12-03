import Foundation

// Движок упражнений (порт src/engine/exercises.ts и courses.ts).
// Ключи повторения те же, что на сайте: L: буква, S: слог, R: слово урока, W: слово словаря, M: огласовка,
// SM: солнечная/лунная, MK: махрадж, Q: вопрос урока, A: артикль, G:/TJ:/TJE: курсы, QW/QF/QA: Коран.

struct Option: Hashable { var label: String; var ar = false; var sub: String? = nil }
struct Stem: Hashable { var ar: String? = nil; var text: String? = nil; var sub: String? = nil; var audio: String? = nil; var audioOnly = false }

enum ExerciseBody: Hashable {
    case choice(stem: Stem?, options: [Option], answer: Int)
    case build(target: String, hint: String?, tiles: [String])
}

struct Exercise: Identifiable, Hashable {
    let id = UUID()
    var type: String
    var prompt: String
    var body: ExerciseBody
    var explain: String
    var srsKey: String?
    var label: String
    var audio: String?

    var options: [Option] { if case let .choice(_, o, _) = body { return o }; return [] }
    var answer: Int { if case let .choice(_, _, a) = body { return a }; return 0 }
    var stem: Stem? { if case let .choice(s, _, _) = body { return s }; return nil }
}

struct ExCtx {
    var lesson: Lesson?
    var newLetters: [Letter]
    var pool: [Letter]
    var marks: [String]
    var reading: [ReadingItem]
    var prevReading: [ReadingItem]
    var tts: Bool
    var rng: RNG
}

enum Exercises {
    private static var c: Catalog { .shared }

    /// Правильный вариант + до 3 уникальных неверных, перемешано.
    static func opts(_ correct: Option, _ wrong: [Option], _ r: inout RNG) -> ([Option], Int) {
        var uniq: [Option] = []
        for o in wrong where o.label != correct.label && !uniq.contains(where: { $0.label == o.label }) { uniq.append(o) }
        let all = ([correct] + uniq.prefix(3)).shuffled(using: &r)
        return (all, all.firstIndex(of: correct) ?? 0)
    }
    static func choice(_ type: String, _ prompt: String, stem: Stem? = nil, _ o: ([Option], Int), explain: String, key: String?, label: String, audio: String? = nil) -> Exercise {
        Exercise(type: type, prompt: prompt, body: .choice(stem: stem, options: o.0, answer: o.1), explain: explain, srsKey: key, label: label, audio: audio)
    }

    static func distract(_ l: Letter, _ pool: [Letter], _ r: inout RNG) -> [Letter] {
        let grp = l.group.flatMap { g in c.alphabet.similarGroups.first { $0.id == g }?.letters } ?? []
        let similar = grp.filter { $0 != l.char }.compactMap { c.letterByChar[$0] }
        let rest = pool.filter { $0.char != l.char && !similar.contains($0) }.shuffled(using: &r)
        let fallback = c.letters.filter { $0.char != l.char }.shuffled(using: &r)
        return similar + rest + fallback
    }
    static func syllable(_ l: Letter, _ m: String) -> String { l.char + (c.markById[m]?.mark ?? "") }
    static func syllableTr(_ l: Letter, _ m: String) -> String { (Arabic.consLat[l.char] ?? "") + (Arabic.markSound[c.markById[m]?.mark ?? ""] ?? "") }
    static func vowelMarks(_ ids: [String]) -> [String] { ids.filter { ["fatha", "kasra", "damma"].contains($0) } }
    static func consonants(_ p: [Letter]) -> [Letter] { p.filter { $0.char != "ا" } }
    static func similarHint(_ l: Letter) -> String {
        guard let g = l.group else { return "" }
        return c.alphabet.similarGroups.first { $0.id == g }?.hint ?? ""
    }
    static func vowelSwaps(_ tr: String) -> [String] {
        var out: [String] = []
        let sw: [Character: [Character]] = ["a": ["i", "u"], "i": ["a", "u"], "u": ["a", "i"]]
        let chars = Array(tr)
        for (i, ch) in chars.enumerated() {
            for rep in sw[ch] ?? [] {
                var x = chars; x[i] = rep
                let s = String(x)
                if !out.contains(s) { out.append(s) }
            }
        }
        return Array(out.prefix(6))
    }

    typealias Gen = (inout ExCtx) -> Exercise?

    static let generators: [String: Gen] = [
        "letterByName": { x in
            guard let l = (x.newLetters.isEmpty ? x.pool : x.newLetters).pickR(&x.rng) else { return nil }
            let o = opts(Option(label: l.char, ar: true), distract(l, x.pool, &x.rng).map { Option(label: $0.char, ar: true) }, &x.rng)
            return choice("letterByName", "Найди букву «\(l.nameRu)» (звук \(l.translit))", o,
                          explain: "«\(l.nameRu)» пишется так: \(l.char). \(similarHint(l))", key: "L:" + l.char, label: "\(l.char) — \(l.nameRu)", audio: l.nameAr)
        },
        "nameByLetter": { x in
            guard let l = (x.newLetters.isEmpty ? x.pool : x.newLetters).pickR(&x.rng) else { return nil }
            let o = opts(Option(label: l.nameRu, sub: l.translit), distract(l, x.pool, &x.rng).map { Option(label: $0.nameRu, sub: $0.translit) }, &x.rng)
            return choice("nameByLetter", "Как называется эта буква?", stem: Stem(ar: l.char), o,
                          explain: "Это \(l.nameRu) (\(l.nameAr)), звук [\(l.ipa)] — \(l.ru).", key: "L:" + l.char, label: "\(l.char) — \(l.nameRu)", audio: l.nameAr)
        },
        "letterBySound": { x in
            guard x.tts, let l = (x.newLetters.isEmpty ? x.pool : x.newLetters).pickR(&x.rng) else { return nil }
            let o = opts(Option(label: l.char, ar: true), distract(l, x.pool, &x.rng).map { Option(label: $0.char, ar: true) }, &x.rng)
            return choice("letterBySound", "Послушай название и выбери букву", stem: Stem(audio: l.nameAr, audioOnly: true), o,
                          explain: "Звучало название буквы \(l.nameRu) — \(l.char).", key: "L:" + l.char, label: "\(l.char) — \(l.nameRu)", audio: l.nameAr)
        },
        "similarLetters": { x in
            let cands = x.newLetters.filter { $0.group != nil }
            guard let l = cands.pickR(&x.rng), let g = c.alphabet.similarGroups.first(where: { $0.id == l.group }) else { return nil }
            let options = g.letters.map { Option(label: $0, ar: true) }.shuffled(using: &x.rng)
            return choice("similarLetters", "Похожие буквы: где «\(l.nameRu)» (\(l.translit))?", (options, options.firstIndex { $0.label == l.char } ?? 0),
                          explain: g.hint, key: "L:" + l.char, label: "\(l.char) — \(l.nameRu)", audio: l.nameAr)
        },
        "letterForm": { x in
            guard let l = (x.newLetters.isEmpty ? x.pool : x.newLetters).pickR(&x.rng), l.char != "ا" else { return nil }
            let f = Arabic.forms(l.char, connects: l.connects)
            let pos = (l.connects ? ["initial", "medial", "final"] : ["final"]).pickR(&x.rng)!
            let posRu = ["initial": "начальная", "medial": "срединная", "final": "конечная"][pos]!
            let glyph = pos == "initial" ? f.initial : pos == "medial" ? f.medial : f.final
            let o = opts(Option(label: l.char, ar: true), distract(l, x.pool, &x.rng).map { Option(label: $0.char, ar: true) }, &x.rng)
            return choice("letterForm", "Это \(posRu) форма какой буквы?", stem: Stem(ar: glyph), o,
                          explain: "Это \(posRu) форма буквы \(l.nameRu) (\(l.char)).\(l.connects ? "" : " Эта буква не соединяется со следующей.")",
                          key: "L:" + l.char, label: "\(l.char) — \(l.nameRu) (формы)")
        },
        "syllableRead": { x in
            let ms = vowelMarks(x.marks)
            let pool = consonants(x.newLetters.isEmpty ? x.pool : x.newLetters)
            guard let l = pool.pickR(&x.rng), let m = ms.pickR(&x.rng) else { return nil }
            let right = syllableTr(l, m)
            var wrong = ms.filter { $0 != m }.map { Option(label: syllableTr(l, $0)) }
            wrong += distract(l, consonants(x.pool), &x.rng).prefix(3).map { Option(label: syllableTr($0, m)) }
            let o = opts(Option(label: right), wrong.shuffled(using: &x.rng), &x.rng)
            let mk = c.markById[m]!
            return choice("syllableRead", "Как читается слог?", stem: Stem(ar: syllable(l, m)), o,
                          explain: "\(l.char) — «\(l.translit)», \(mk.nameRu.lowercased()) — «\(mk.sound)»: \(right).",
                          key: "S:" + syllable(l, m), label: "\(syllable(l, m)) — \(right)", audio: syllable(l, m))
        },
        "markSound": { x in
            let lm = x.lesson?.vowels ?? []
            let target = (lm.isEmpty ? x.marks : lm).filter { $0 != "sukun" && $0 != "shadda" && c.markById[$0] != nil }
            guard let m = target.pickR(&x.rng), let l = consonants(x.pool).pickR(&x.rng) else { return nil }
            let family = m.hasPrefix("tanwin") ? ["tanwin-fath", "tanwin-kasr", "tanwin-damm"] : ["fatha", "kasra", "damma"]
            guard family.contains(m) else { return nil }
            let options = family.compactMap { c.markById[$0] }.map { Option(label: $0.nameRu, sub: "«\($0.sound)»") }
            return choice("markSound", "Какая огласовка стоит у буквы?", stem: Stem(ar: syllable(l, m)), (options, family.firstIndex(of: m)!),
                          explain: c.markById[m]!.short, key: "M:" + m, label: c.markById[m]!.nameRu, audio: syllable(l, m))
        },
        "wordRead": { x in
            let items = x.reading.filter { !$0.ar.contains(" ") }
            guard let r = items.pickR(&x.rng) else { return nil }
            let pool = (x.reading + x.prevReading).filter { $0.tr != r.tr }.map { Option(label: $0.tr) }
            let o = opts(Option(label: r.tr), pool.shuffled(using: &x.rng) + vowelSwaps(r.tr).map { Option(label: $0) }, &x.rng)
            guard o.0.count >= 2 else { return nil }
            return choice("wordRead", "Прочитай слово", stem: Stem(ar: r.ar), o,
                          explain: "\(r.ar) читается «\(r.tr)»\(r.ru.map { " — \($0)" } ?? "").", key: "R:" + r.ar, label: "\(r.ar) — \(r.tr)", audio: r.ar)
        },
        "wordMeaning": { x in
            let items = x.reading.filter { $0.ru != nil }
            guard items.count >= 2, let r = items.pickR(&x.rng), let ru = r.ru else { return nil }
            let pool = (x.reading + x.prevReading).compactMap { $0.ru }.filter { $0 != ru }.map { Option(label: $0) }
            let o = opts(Option(label: ru), pool.shuffled(using: &x.rng), &x.rng)
            return choice("wordMeaning", "Что значит это слово?", stem: Stem(ar: r.ar, sub: r.tr), o,
                          explain: "\(r.ar) (\(r.tr)) — \(ru).", key: "R:" + r.ar, label: "\(r.ar) — \(ru)", audio: r.ar)
        },
        "buildWord": { x in
            let items = x.reading.filter { !$0.ar.contains(" ") && (2...6).contains(Arabic.graphemes($0.ar).count) }
            guard let r = items.pickR(&x.rng) else { return nil }
            let g = Arabic.graphemes(r.ar)
            let marks = vowelMarks(x.marks).compactMap { c.markById[$0]?.mark }
            var extra: [String] = []
            for l in consonants(x.pool).sampleR(2, &x.rng) { extra.append(l.char + (marks.pickR(&x.rng) ?? "")) }
            let tiles = (g + extra.filter { !g.contains($0) }).shuffled(using: &x.rng)
            return Exercise(type: "buildWord", prompt: "Собери слово из букв (справа налево)",
                            body: .build(target: r.ar, hint: r.tr + (r.ru.map { " — " + $0 } ?? ""), tiles: tiles),
                            explain: "Слово \(r.ar) — «\(r.tr)».", srsKey: "R:" + r.ar, label: "\(r.ar) — \(r.tr)", audio: r.ar)
        },
        "longShort": { x in
            guard x.lesson?.kind == "long",
                  let l = consonants(x.pool).filter({ !["و", "ي"].contains($0.char) }).pickR(&x.rng) else { return nil }
            let cl = Arabic.consLat[l.char] ?? ""
            let pairs = [(l.char + "\u{064E}", l.char + "\u{064E}ا", cl + "a", cl + "ā"),
                         (l.char + "\u{0650}", l.char + "\u{0650}ي", cl + "i", cl + "ī"),
                         (l.char + "\u{064F}", l.char + "\u{064F}و", cl + "u", cl + "ū")]
            let p = pairs.pickR(&x.rng)!
            let wantLong = Bool.random(using: &x.rng)
            let options = [Option(label: p.0, ar: true), Option(label: p.1, ar: true)].shuffled(using: &x.rng)
            let target = wantLong ? p.1 : p.0
            return choice("longShort", "Где написано «\(wantLong ? p.3 : p.2)»?", (options, options.firstIndex { $0.label == target }!),
                          explain: wantLong ? "Долгий гласный: после огласовки стоит буква-удлинитель — \(p.1)." : "Краткий гласный: только огласовка, без буквы-удлинителя — \(p.0).",
                          key: "S:" + target, label: "\(target) — \(wantLong ? p.3 : p.2)", audio: target)
        },
        "sunMoon": { x in
            guard x.lesson?.kind == "article", let e = c.readingRules.articleExamples.pickR(&x.rng) else { return nil }
            return articleEx(e, key: "A:" + e.ar)
        },
        "sunMoonLetter": { x in
            guard x.lesson?.kind == "article", let ch = (c.readingRules.sunLetters + c.readingRules.moonLetters).pickR(&x.rng) else { return nil }
            return sunMoonLetter(ch)
        },
        "makhrajZone": { x in
            guard x.lesson?.kind == "makharij" else { return nil }
            let zones = c.makharij.zones.filter { ["throat", "tongue", "lips"].contains($0.id) }
            guard let z = zones.pickR(&x.rng), let ch = z.letters.pickR(&x.rng) else { return nil }
            return choice("makhrajZone", "Где образуется звук «\(c.letterByChar[ch]?.nameRu ?? "Хамза")» (\(ch))?", stem: Stem(ar: ch),
                          (zones.map { Option(label: $0.nameRu, sub: $0.nameAr) }, zones.firstIndex { $0.id == z.id }!),
                          explain: "\(ch) — \(z.nameRu) (\(z.nameAr)). \(z.explain)", key: "MK:" + ch, label: "\(ch) — \(z.nameRu)")
        },
    ]

    static func articleEx(_ e: ArticleExample, key: String) -> Exercise {
        choice("sunMoon", "Какая буква после артикля?", stem: Stem(ar: e.ar),
               ([Option(label: "Лунная", sub: "лям читается"), Option(label: "Солнечная", sub: "лям не читается")], e.type == "moon" ? 0 : 1),
               explain: e.type == "moon" ? "Лунная буква: лям читается — «\(e.tr)»." : "Солнечная буква: лям не читается, буква удваивается — «\(e.tr)».",
               key: key, label: "\(e.ar) — \(e.tr)", audio: e.ar)
    }
    static func sunMoonLetter(_ ch: String) -> Exercise {
        let sun = c.readingRules.sunLetters.contains(ch)
        return choice("sunMoonLetter", "Эта буква солнечная или лунная?", stem: Stem(ar: ch), ([Option(label: "Лунная"), Option(label: "Солнечная")], sun ? 1 : 0),
                      explain: "\(ch) — \(sun ? "солнечная: перед ней лям артикля не читается" : "лунная: перед ней лям артикля читается").",
                      key: "SM:" + ch, label: "\(ch) — \(sun ? "солнечная" : "лунная")")
    }

    static func types(for l: Lesson) -> [String] {
        switch l.kind {
        case "letters": return ["nameByLetter", "letterByName", "similarLetters", "letterForm", "letterBySound", "syllableRead", "wordRead", "wordMeaning", "buildWord"]
        case "vowel": return ["markSound", "syllableRead", "wordRead", "wordMeaning", "buildWord"]
        case "long": return ["longShort", "wordRead", "wordMeaning", "buildWord"]
        case "article": return ["sunMoon", "sunMoonLetter", "wordRead", "wordMeaning"]
        case "rule": return ["wordRead", "wordMeaning", "buildWord"]
        case "makharij": return ["makhrajZone"]
        default: return []
        }
    }

    static func ctx(_ l: Lesson, tts: Bool, rng: RNG = RNG()) -> ExCtx {
        let k = c.knowledgeAt(l.id)
        return ExCtx(lesson: l, newLetters: (l.letters ?? []).compactMap { c.letterByChar[$0] },
                     pool: k.letters.compactMap { c.letterByChar[$0] }, marks: k.marks,
                     reading: l.reading ?? [], prevReading: k.prevReading, tts: tts, rng: rng)
    }

    /// n упражнений для урока: типы чередуются, повторы исключены.
    static func forLesson(_ l: Lesson, n: Int, tts: Bool, rng: RNG = RNG()) -> [Exercise] {
        var x = ctx(l, tts: tts, rng: rng)
        let ts = types(for: l)
        guard !ts.isEmpty else { return [] }
        var out: [Exercise] = []
        var seen = Set<String>()
        var guardN = 0
        var i = Int.random(in: 0..<ts.count, using: &x.rng)
        while out.count < n && guardN < n * 25 {
            guardN += 1
            let t = ts[i % ts.count]; i += 1
            guard let ex = generators[t]?(&x) else { continue }
            let sig: String
            switch ex.body {
            case let .choice(stem, options, answer): sig = ex.type + "|" + (stem?.ar ?? stem?.audio ?? "") + options[answer].label
            case let .build(target, _, _): sig = ex.type + "|" + target
            }
            if seen.insert(sig).inserted { out.append(ex) }
        }
        return out
    }

    // MARK: Словарь и повторение

    static func wordToMeaning(_ w: Word, _ pool: [Word], _ r: inout RNG) -> Exercise {
        let o = opts(Option(label: w.ru), pool.filter { $0.id != w.id && $0.ru != w.ru }.shuffled(using: &r).map { Option(label: $0.ru) }, &r)
        return choice("vocabMeaning", "Что значит это слово?", stem: Stem(ar: w.ar, sub: w.tr), o,
                      explain: "\(w.ar) (\(w.tr)) — \(w.ru).", key: "W:" + w.id, label: "\(w.ar) — \(w.ru)", audio: w.ar)
    }
    static func meaningToWord(_ w: Word, _ pool: [Word], _ r: inout RNG) -> Exercise {
        let same = pool.filter { $0.id != w.id && $0.cat == w.cat }.shuffled(using: &r)
        let all = (same + pool.shuffled(using: &r)).filter { $0.id != w.id }
        let o = opts(Option(label: w.ar, ar: true), all.map { Option(label: $0.ar, ar: true) }, &r)
        return choice("vocabWord", "Как по-арабски «\(w.ru)»?", o, explain: "«\(w.ru)» — \(w.ar) (\(w.tr)).", key: "W:" + w.id, label: "\(w.ar) — \(w.ru)", audio: w.ar)
    }
    static func letterReview(_ l: Letter, _ r: inout RNG) -> Exercise {
        var x = ExCtx(lesson: nil, newLetters: [l], pool: c.letters, marks: [], reading: [], prevReading: [], tts: false, rng: r)
        let g = Bool.random(using: &r) ? generators["nameByLetter"]! : generators["letterByName"]!
        let ex = g(&x)!
        r = x.rng
        return ex
    }

    /// Упражнение для ключа интервального повторения.
    static func forKey(_ key: String, _ r: inout RNG) -> Exercise? {
        let parts = key.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        let kind = parts[0], rest = parts.count > 1 ? parts[1] : ""
        switch kind {
        case "L": return c.letterByChar[rest].map { letterReview($0, &r) }
        case "W":
            guard let w = c.wordById[rest] else { return nil }
            return Bool.random(using: &r) ? wordToMeaning(w, c.words, &r) : meaningToWord(w, c.words, &r)
        case "M":
            guard let m = c.markById[rest] else { return nil }
            let fam = rest.hasPrefix("tanwin") ? ["tanwin-fath", "tanwin-kasr", "tanwin-damm"] : ["fatha", "kasra", "damma"]
            guard let ai = fam.firstIndex(of: rest), let l = c.letters.filter({ !["ا", "و", "ي"].contains($0.char) }).pickR(&r) else { return nil }
            return choice("markSound", "Какая огласовка стоит у буквы?", stem: Stem(ar: l.char + m.mark),
                          (fam.compactMap { c.markById[$0] }.map { Option(label: $0.nameRu, sub: "«\($0.sound)»") }, ai),
                          explain: m.short, key: key, label: m.nameRu, audio: l.char + m.mark)
        case "SM": return sunMoonLetter(rest)
        case "MK":
            let zones = c.makharij.zones.filter { ["throat", "tongue", "lips"].contains($0.id) }
            guard let ai = zones.firstIndex(where: { $0.letters.contains(rest) }) else { return nil }
            return choice("makhrajZone", "Где образуется звук \(rest)?", stem: Stem(ar: rest), (zones.map { Option(label: $0.nameRu, sub: $0.nameAr) }, ai),
                          explain: "\(rest) — \(zones[ai].nameRu).", key: key, label: "\(rest) — \(zones[ai].nameRu)")
        case "Q":
            let p = rest.split(separator: ":").map(String.init)
            guard p.count == 2, let qi = Int(p[1]), let q = c.lessonById[p[0]]?.quiz?[safe: qi] else { return nil }
            return quizEx(q, type: "quiz", key: key, &r)
        case "A":
            return c.readingRules.articleExamples.first { $0.ar == rest }.map { articleEx($0, key: key) }
        case "R", "S":
            for l in c.allLessons {
                guard let hit = (l.reading ?? []).first(where: { $0.ar == rest }) else { continue }
                let k = c.knowledgeAt(l.id)
                let others = (l.reading ?? []).filter { $0.ar != rest }
                let pool = (others + k.prevReading).map { Option(label: $0.tr) }
                let o = opts(Option(label: hit.tr), pool.shuffled(using: &r) + vowelSwaps(hit.tr).map { Option(label: $0) }, &r)
                return choice("wordRead", "Прочитай", stem: Stem(ar: rest), o,
                              explain: "\(rest) — «\(hit.tr)»\(hit.ru.map { ", " + $0 } ?? "").", key: key, label: "\(rest) — \(hit.tr)", audio: rest)
            }
            if kind == "S" {
                let bare = Arabic.stripHarakat(rest)
                guard let first = bare.first, let base = c.letterByChar[String(first)] else { return nil }
                guard let mark = rest.unicodeScalars.map({ String($0) }).first(where: { Arabic.markSound[$0] != nil }) else { return nil }
                let long: [String: String] = ["ا": "ā", "ي": "ī", "و": "ū"]
                let last = String(rest.unicodeScalars.last.map { Character($0) } ?? " ")
                let cl = Arabic.consLat[base.char] ?? ""
                let right = cl + ((long[last] != nil && rest.unicodeScalars.count > 2) ? long[last]! : Arabic.markSound[mark]!)
                let wrong = ["a", "i", "u"].map { cl + $0 }.filter { $0 != right }.map { Option(label: $0) }
                return choice("syllableRead", "Как читается слог?", stem: Stem(ar: rest), opts(Option(label: right), wrong, &r),
                              explain: "\(rest) — «\(right)».", key: key, label: "\(rest) — \(right)", audio: rest)
            }
            return nil
        default:
            return Courses.forKey(key, &r)
        }
    }

    static func quizEx(_ q: QuizQ, type: String, key: String?, label: String? = nil, stemAr: String? = nil, _ r: inout RNG) -> Exercise {
        let order = Array(q.options.indices).shuffled(using: &r)
        let options = order.map { Option(label: q.options[$0], ar: Arabic.isArabic(q.options[$0])) }
        return choice(type, q.q, stem: stemAr.map { Stem(ar: $0) }, (options, order.firstIndex(of: q.answer) ?? 0), explain: q.explain, key: key, label: label ?? q.q)
    }
}

// MARK: - Курсы: грамматика, таджвид, Коран

enum Courses {
    private static var c: Catalog { .shared }

    static func grammarQuiz(_ l: GrLesson, _ r: inout RNG) -> [Exercise] {
        l.quiz.indices.compactMap { grammarQ(l, $0, &r) }
    }
    static func grammarQ(_ l: GrLesson, _ i: Int, _ r: inout RNG) -> Exercise? {
        guard let q = l.quiz[safe: i] else { return nil }
        return Exercises.quizEx(q, type: "grammar", key: "G:\(l.id):\(i)", label: "\(l.title): \(q.q)", stemAr: q.ar, &r)
    }

    /// «Изхар: …» → «Изхар».
    static func ruleLabel(_ note: String) -> String? {
        guard let m = note.range(of: "^[^:—]{3,32}:", options: .regularExpression) else { return nil }
        return String(note[m].dropLast()).trimmingCharacters(in: .whitespaces)
    }

    static func tajweedQuiz(_ l: TjLesson, _ r: inout RNG) -> [Exercise] {
        var out: [Exercise] = []
        for i in (l.quiz ?? []).indices { if let e = tjQ(l, i, &r) { out.append(e) } }
        let labels = Set((l.examples ?? []).compactMap { ruleLabel($0.note) })
        if labels.count >= 2 { for i in (l.examples ?? []).indices { if let e = tjE(l, i, &r) { out.append(e) } } }
        return Array(out.shuffled(using: &r).prefix(10))
    }
    static func tjQ(_ l: TjLesson, _ i: Int, _ r: inout RNG) -> Exercise? {
        guard let q = l.quiz?[safe: i] else { return nil }
        return Exercises.quizEx(q, type: "tajweed", key: "TJ:\(l.id):\(i)", &r)
    }
    static func tjE(_ l: TjLesson, _ i: Int, _ r: inout RNG) -> Exercise? {
        guard let e = l.examples?[safe: i], let lab = ruleLabel(e.note) else { return nil }
        let labels = (l.examples ?? []).compactMap { ruleLabel($0.note) }.uniqued()
        let o = Exercises.opts(Option(label: lab), labels.filter { $0 != lab }.shuffled(using: &r).map { Option(label: $0) }, &r)
        return Exercises.choice("tajweedRule", "Какое правило действует? (сура \(e.s), аят \(e.a))", stem: Stem(ar: e.frag), o,
                                explain: e.note, key: "TJE:\(l.id):\(i)", label: "\(e.frag) — \(lab)")
    }

    static func qwordMeaning(_ w: QWord, _ r: inout RNG) -> Exercise {
        let o = Exercises.opts(Option(label: w.ru), c.qwords.words.filter { $0.id != w.id }.shuffled(using: &r).map { Option(label: $0.ru) }, &r)
        return Exercises.choice("qword", "Что значит это слово? (сура \(w.s), аят \(w.a))", stem: Stem(ar: w.ar, sub: w.tr), o,
                                explain: "\(w.ar) — \(w.ru). Корень: \(w.root).", key: "QW:" + w.id, label: "\(w.ar) — \(w.ru)")
    }
    static func qwordFind(_ w: QWord, _ r: inout RNG) -> Exercise? {
        guard let ayah = c.quran.suras[String(w.s)]?.ayat[safe: w.a - 1] else { return nil }
        let tokens = ayah.split(separator: " ").map(String.init)
            .filter { $0 != w.ar && !$0.contains(w.ar) && !w.ar.contains($0) && Arabic.hasArabic($0) }.uniqued()
        guard !tokens.isEmpty else { return nil }
        let o = Exercises.opts(Option(label: w.ar, ar: true), tokens.shuffled(using: &r).map { Option(label: $0, ar: true) }, &r)
        return Exercises.choice("qfind", "Найдите в аяте слово «\(w.ru)»", stem: Stem(ar: ayah, sub: "сура \(w.s), аят \(w.a)"), o,
                                explain: "«\(w.ru)» — \(w.ar) (\(w.tr)).", key: "QF:" + w.id, label: "\(w.ar) — \(w.ru)")
    }
    static func ayahRead(_ s: Int, _ a: Int, _ r: inout RNG) -> Exercise? {
        guard let t = c.quran.suras[String(s)], let right = t.tr[safe: a - 1] else { return nil }
        let pool = (t.tr.enumerated().filter { $0.offset != a - 1 }.map(\.element) + c.quran.suras.values.flatMap(\.tr)).filter { $0 != right }
        let o = Exercises.opts(Option(label: right), pool.shuffled(using: &r).map { Option(label: $0) }, &r)
        return Exercises.choice("ayahRead", "Прочитайте аят и выберите верное чтение (сура \(s), аят \(a))", stem: Stem(ar: t.ayat[a - 1]), o,
                                explain: "Чтение: \(right). Смысл (Саблуков): \(t.ru[a - 1])", key: "QA:\(s):\(a)", label: "\(s):\(a)")
    }

    static func forKey(_ key: String, _ r: inout RNG) -> Exercise? {
        let p = key.split(separator: ":").map(String.init)
        guard p.count >= 2 else { return nil }
        switch p[0] {
        case "G": guard p.count == 3, let l = c.grById[p[1]], let i = Int(p[2]) else { return nil }; return grammarQ(l, i, &r)
        case "TJ": guard p.count == 3, let l = c.tjById[p[1]], let i = Int(p[2]) else { return nil }; return tjQ(l, i, &r)
        case "TJE": guard p.count == 3, let l = c.tjById[p[1]], let i = Int(p[2]) else { return nil }; return tjE(l, i, &r)
        case "QW": return c.qwords.words.first { $0.id == p[1] }.map { qwordMeaning($0, &r) }
        case "QF": return c.qwords.words.first { $0.id == p[1] }.flatMap { qwordFind($0, &r) }
        case "QA": guard p.count == 3, let s = Int(p[1]), let a = Int(p[2]) else { return nil }; return ayahRead(s, a, &r)
        default: return nil
        }
    }

    // «Мой путь к Корану»
    static let pathSuras = [1, 112, 113, 114, 108, 103, 110, 109, 107, 97, 111, 106, 105, 104]
    static let stages: [(id: String, title: String, text: String)] = [
        ("qp-1", "Слова из Корана", "Ключевые слова коротких сур и их значение в аяте."),
        ("qp-2", "Слово внутри аята", "Найдите знакомое слово в настоящем аяте."),
        ("qp-3", "Короткие аяты", "Прочитайте короткий аят и выберите верное чтение."),
        ("qp-4", "Полные аяты", "То же для длинных аятов."),
        ("qp-5", "Короткие суры", "Читаем суры целиком: Аль-Фатиха, Аль-Ихляс, Аль-Фаляк, Ан-Нас и другие."),
        ("qp-6", "Чтение с подсказками", "Читайте сами; транслитерация открывается нажатием."),
        ("qp-7", "Без подсказок и заучивание", "Только арабский текст; режим заучивания скрывает слова."),
    ]
    static func stageExercises(_ id: String, _ r: inout RNG) -> [Exercise] {
        let ws = c.qwords.words
        if id == "qp-1" { return ws.sampleR(10, &r).map { qwordMeaning($0, &r) } }
        if id == "qp-2" { return ws.sampleR(10, &r).compactMap { qwordFind($0, &r) } }
        let refs = pathSuras.flatMap { s in (c.quran.suras[String(s)]?.ayat ?? []).enumerated().map { (s: s, a: $0.offset + 1, n: $0.element.split(separator: " ").count) } }
        if id == "qp-3" { return refs.filter { $0.n <= 4 }.sampleR(8, &r).compactMap { ayahRead($0.s, $0.a, &r) } }
        if id == "qp-4" { return refs.filter { $0.n > 4 }.sampleR(8, &r).compactMap { ayahRead($0.s, $0.a, &r) } }
        return []
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

import Foundation

#if DEBUG
/// Только для проверочной сборки в симуляторе: открыть экран и заполнить пример прогресса
/// (аргументы запуска -screenshotRoute <экран> -demo YES). В версии для телефона этого кода нет.
enum DebugHooks {
    static func apply(_ router: Router) {
        let d = UserDefaults.standard
        if d.bool(forKey: "demo") && !Store.shared.state.hasProgress { seedDemo() }
        guard let r = d.string(forKey: "screenshotRoute") else { return }
        switch r {
        case "learn": router.tab = .learn
        case "practice": router.tab = .practice
        case "quran": router.tab = .quran
        case "profile": router.tab = .profile
        case "lesson":
            Store.shared.setLessonPos("l-bt", step: 0, total: 1)
            router.open(.lesson("l-bt"), onTab: .learn)
        case "lesson-letter", "lesson-ex":
            let l = Catalog.shared.lessonById["l-bt"]!
            let steps = LessonView.buildSteps(l, tts: true)
            let idx = steps.firstIndex { step in
                if r == "lesson-ex", case .ex = step { return true }
                if r == "lesson-letter", case .letter = step { return true }
                return false
            } ?? 1
            Store.shared.setLessonPos("l-bt", step: max(1, idx), total: steps.count)
            router.open(.lesson("l-bt"), onTab: .learn)
        case "sura": router.open(.sura(1), onTab: .quran)
        case "sura-memorize": router.open(.sura(112, mode: .memorize), onTab: .quran)
        case "alphabet": router.open(.alphabet, onTab: .learn)
        case "letter": router.open(.letter("ba"), onTab: .learn)
        case "makharij": router.open(.makharij, onTab: .learn)
        case "makhraj-front": d.set("front", forKey: "makhrajPhoto"); router.open(.makharij, onTab: .learn)
        case "makhraj-v2": router.open(.makhrajView(2), onTab: .learn)
        case "makhraj-v4": router.open(.makhrajView(4), onTab: .learn)
        case "makhraj-v5": router.open(.makhrajView(5), onTab: .learn)
        case "dictionary": router.open(.dictionary, onTab: .learn)
        case "word": router.open(.word(Catalog.shared.words[3].id), onTab: .learn)
        case "grammar": router.open(.grammarLesson(Catalog.shared.grammar.lessons[1].id), onTab: .learn)
        case "tajweed": router.open(.tajweedLesson(Catalog.shared.tajweed.lessons[1].id), onTab: .learn)
        case "review": router.open(.review(.letters), onTab: .practice)
        case "flashcards": router.open(.flashcards, onTab: .practice)
        case "account": router.open(.account, onTab: .profile)
        case "settings": router.open(.settings, onTab: .profile)
        case "icons": router.open(.iconPicker, onTab: .profile)
        case "theme-sand", "theme-night", "theme-rose", "theme-emerald":
            ThemeStore.shared.current = AppTheme.by(String(r.dropFirst(6)))
        case "reminders": router.open(.reminders, onTab: .profile)
        case "stage": router.open(.quranStage("qp-1"), onTab: .quran)
        default: break
        }
    }

    private static func seedDemo() {
        let c = Catalog.shared
        let s = Store.shared
        for l in c.allLessons.prefix(9) { s.completeLesson(l.id, score: 80 + (l.id.count % 20)) }
        for l in c.letters.prefix(10) { s.grade("L:" + l.char, 5); s.grade("L:" + l.char, 5) }
        for w in c.words.prefix(24) { s.grade("W:" + w.id, 4) }
        s.grade("W:" + c.words[30].id, 1, label: "\(c.words[30].ar) — \(c.words[30].ru)")
        s.setName("Амина")
        s.toggleFavorite(c.words[5].id)
        s.toggleBookmark("1:5")
        s.setLastRead(112, 2)
        s.update { st in
            let cal = Calendar.current
            for i in 0..<9 {
                let d = cal.date(byAdding: .day, value: -i, to: Date())!
                st.days[AppState.dayKey(d)] = DayStat(xp: i == 0 ? 18 : [34, 41, 30, 52, 30, 36, 45, 31][i - 1], seconds: 600)
            }
            st.xp = 420
        }
    }
}
#endif

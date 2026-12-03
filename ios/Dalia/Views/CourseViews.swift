import SwiftUI

// Курсы таджвида и грамматики.

struct CourseNodeList: View {
    let items: [(id: String, title: String, titleAr: String, icon: String, sub: String?)]
    let route: (String) -> Route
    var body: some View {
        let s = Store.shared.state
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, l in
                if i > 0 { ListRowDivider() }
                NavRow(route: route(l.id)) {
                    ZStack {
                        Circle().fill(s.isDone(l.id) ? Palette.green : Palette.mintSoft)
                        if s.isDone(l.id) { Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(.white) }
                        else { Text(Self.iconText(l.icon)).font(Fonts.ar(20)).foregroundStyle(Palette.accent) }
                    }
                    .frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(i + 1). \(l.title)").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                        HStack(spacing: 6) {
                            Text(l.titleAr).font(Fonts.ar(15)).foregroundStyle(Palette.ink2)
                            if let sub = l.sub { Text("· \(sub)").font(.caption).foregroundStyle(Palette.ink2) }
                        }
                    }
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
            }
        }
        .glassCard(20, padding: 0)
    }
    static func iconText(_ icon: String) -> String {
        if let s = icon.unicodeScalars.first, icon.unicodeScalars.count == 1,
           (0x064B...0x0652).contains(s.value) || (0x06D6...0x06ED).contains(s.value) || s.value == 0x0653 { return "\u{0640}" + icon }
        return icon
    }
}

// MARK: - Таджвид

struct TajweedIndexView: View {
    var body: some View {
        let t = Catalog.shared.tajweed
        Screen(title: "Таджвид") {
            PageIntro(ar: "التَّجْوِيد", sub: "Правила чтения Корана. Чтение: \(t.riwaya). Все примеры — из аятов, с номером суры и аята.")
            Notice(text: t.disclaimer, tone: .gold)
            CourseNodeList(items: t.lessons.map { ($0.id, $0.title, $0.titleAr, $0.icon, $0.examples.map { "\($0.count) примеров" } ?? "введение") }) { .tajweedLesson($0) }
        }
    }
}

struct TajweedExampleCard: View {
    let e: TjExample
    var body: some View {
        let c = Catalog.shared
        let color = TajweedPalette.colors[e.rule] ?? Palette.accent
        if let ayah = c.quran.suras[String(e.s)]?.ayat[safe: e.a - 1] {
            VStack(alignment: .leading, spacing: 8) {
                Text(highlight(ayah, e.frag, color))
                    .font(Fonts.quran(26)).foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.trailing).lineSpacing(10)
                    .environment(\.layoutDirection, .rightToLeft)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                (Text(e.frag).font(Fonts.quran(20)).foregroundColor(color) + Text(" — ") + Text(Rich.attributed(e.note))).font(.footnote)
                HStack {
                    Text("Сура \(c.suraTitle(e.s)) (\(e.s)), аят \(e.a)").font(.caption).foregroundStyle(Palette.ink2)
                    Spacer()
                    NavigationLink(value: Route.sura(e.s, ayah: e.a)) { Label("Открыть", systemImage: "book") }.font(.caption.weight(.semibold))
                    Button {
                        let s = Store.shared.state.settings
                        let r = Catalog.shared.reciter(s.reciter)
                        let id = r.byAyah ? r.id : "ar.alafasy"
                        Recitation.shared.play(reciter: id, sura: e.s, .init(from: e.a, single: true, repeatAyah: 1, rate: s.quranRate))
                    } label: { Label("Слушать", systemImage: "play.fill") }.font(.caption.weight(.semibold))
                }
            }
            .glassCard(20)
        }
    }
    private func highlight(_ ayah: String, _ frag: String, _ col: Color) -> AttributedString {
        var a = AttributedString(ayah)
        if let r = a.range(of: frag.precomposedStringWithCanonicalMapping) {
            a[r].foregroundColor = col
            a[r].backgroundColor = col.opacity(0.13)
        }
        return a
    }
}

struct TajweedLessonView: View {
    let id: String
    @State private var mode = 0
    var body: some View {
        let c = Catalog.shared
        if let l = c.tjById[id], let idx = c.tajweed.lessons.firstIndex(of: l) {
            let next = c.tajweed.lessons[safe: idx + 1]
            Screen(title: l.title, large: false) {
                Text(l.titleAr).font(Fonts.ar(24)).foregroundStyle(Palette.accent).frame(maxWidth: .infinity)
                Picker("", selection: $mode) { Text("Изучение").tag(0); Text("Проверка").tag(1) }.pickerStyle(.segmented)
                if mode == 0 {
                    ForEach(l.sections, id: \.self) { s in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(s.title).font(.headline)
                            RichText(s.text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard(20)
                    }
                    if let ex = l.examples, !ex.isEmpty {
                        SectionTitle(title: "Примеры из Корана")
                        ForEach(ex, id: \.self) { TajweedExampleCard(e: $0) }
                        Text("Цветовая разметка — учебная и в тексте Корана отсутствует. Прослушайте каждый пример у чтеца и повторите вслух.").font(.caption).foregroundStyle(Palette.ink2)
                    }
                    Button("Проверить себя") { withAnimation { mode = 1 } }.buttonStyle(PrimaryButtonStyle())
                    if let next { NavigationLink(value: Route.tajweedLesson(next.id)) { Text("Дальше: \(next.title)").lineLimit(1) }.buttonStyle(SecondaryButtonStyle()) }
                } else {
                    QuizRunner(make: { var r = RNG(); return Courses.tajweedQuiz(l, &r) }, lessonId: l.id, title: l.title) { withAnimation { mode = 0 } }
                }
            }
        } else {
            Screen(title: "Таджвид") { Notice(text: "Урок не найден.") }
        }
    }
}

// MARK: - Грамматика

struct GrammarIndexView: View {
    var body: some View {
        let g = Catalog.shared.grammar
        Screen(title: "Грамматика") {
            PageIntro(ar: "النَّحْو وَالصَّرْف", sub: "Нахв — синтаксис и падежи. Сарф — формы слов и глаголов. Можно идти по порядку или открыть нужную тему.")
            Text(g.note).font(.caption).foregroundStyle(Palette.ink2)
            SectionTitle(title: "Нахв", ar: "النحو")
            CourseNodeList(items: g.lessons.filter { $0.track == "nahw" }.map { ($0.id, $0.title, $0.titleAr, $0.icon, nil) }) { .grammarLesson($0) }
            SectionTitle(title: "Сарф", ar: "الصرف")
            CourseNodeList(items: g.lessons.filter { $0.track == "sarf" }.map { ($0.id, $0.title, $0.titleAr, $0.icon, nil) }) { .grammarLesson($0) }
        }
    }
}

struct GrammarLessonView: View {
    let id: String
    @State private var mode = 0
    var body: some View {
        let c = Catalog.shared
        if let l = c.grById[id], let idx = c.grammar.lessons.firstIndex(of: l) {
            let next = c.grammar.lessons[safe: idx + 1]
            Screen(title: l.title, large: false) {
                Text(l.titleAr).font(Fonts.ar(24)).foregroundStyle(Palette.accent).frame(maxWidth: .infinity)
                Picker("", selection: $mode) { Text("Изучение").tag(0); Text("Проверка").tag(1) }.pickerStyle(.segmented)
                if mode == 0 {
                    ForEach(l.sections, id: \.self) { s in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(s.title).font(.headline)
                            RichText(s.text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard(20)
                    }
                    if let t = l.table { GrammarTable(table: t) }
                    if let m = l.mistakes, !m.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Типичные ошибки").font(.headline)
                            ForEach(m, id: \.self) { x in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "exclamationmark.circle").foregroundStyle(Palette.goldInk)
                                    RichText(x).font(.footnote)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard(20)
                    }
                    Button("Проверить себя (\(l.quiz.count))") { withAnimation { mode = 1 } }.buttonStyle(PrimaryButtonStyle())
                    if let next { NavigationLink(value: Route.grammarLesson(next.id)) { Text("Дальше: \(next.title)").lineLimit(1) }.buttonStyle(SecondaryButtonStyle()) }
                } else {
                    QuizRunner(make: { var r = RNG(); return Courses.grammarQuiz(l, &r) }, lessonId: l.id, title: l.title) { withAnimation { mode = 0 } }
                }
            }
        } else {
            Screen(title: "Грамматика") { Notice(text: "Урок не найден.") }
        }
    }
}

/// Таблица урока грамматики: арабские столбцы — шрифтом Amiri, у строк — озвучка.
struct GrammarTable: View {
    let table: GrTable
    var body: some View {
        let arCols = table.head.indices.map { c in table.rows.contains { r in r[safe: c].map { Arabic.isArabic($0) && $0.range(of: "[a-zа-я]", options: [.regularExpression, .caseInsensitive]) == nil } ?? false } }
        let trCol = table.head.firstIndex(of: "Чтение")
        ScrollView(.horizontal) {
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
                GridRow {
                    ForEach(Array(table.head.enumerated()), id: \.offset) { _, h in Text(h).font(.caption.weight(.bold)).foregroundStyle(Palette.ink2) }
                    Text("")
                }
                Divider().overlay(Palette.line)
                ForEach(Array(table.rows.enumerated()), id: \.offset) { _, r in
                    GridRow {
                        ForEach(Array(r.enumerated()), id: \.offset) { ci, cell in
                            if arCols[safe: ci] == true { ArabicText(text: cell, size: 22) }
                            else if ci == trCol { Text(cell).font(.footnote.italic()).foregroundStyle(Palette.accent) }
                            else { RichText(cell).font(.footnote) }
                        }
                        if arCols.first == true, let first = r.first { SpeakButton(text: first, size: 30) } else { Text("") }
                    }
                }
            }
            .padding(16)
        }
        .scrollIndicators(.hidden)
        .glassCard(20, padding: 0)
    }
}

import SwiftUI

// Коран: «Мой путь к Корану», 114 сур, закладки, «Понимай Коран», чтение с чтецом.

struct QuranHomeView: View {
    @State private var tab = 0
    var body: some View {
        let s = Store.shared.state
        let c = Catalog.shared
        Screen(title: "Коран") {
            PageIntro(ar: "الْقُرْآن الْكَرِيم", sub: nil)
            if let lr = s.lastRead {
                NavigationLink(value: Route.sura(lr.s, ayah: lr.a)) {
                    HStack(spacing: 12) {
                        Image(systemName: "bookmark.fill").foregroundStyle(Palette.goldInk).frame(width: 40, height: 40).background(Circle().fill(Palette.goldSoft))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Продолжить чтение").font(.headline).foregroundStyle(Palette.ink)
                            Text("\(c.suraTitle(lr.s)), аят \(lr.a)").font(.footnote).foregroundStyle(Palette.ink2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Palette.ink2.opacity(0.6))
                    }
                    .glassCard(20, interactive: true)
                }
                .buttonStyle(.plain)
            }
            Picker("Раздел", selection: $tab) {
                Text("Путь").tag(0); Text("Суры").tag(1); Text("Джузы").tag(4); Text("Закладки").tag(2); Text("Слова").tag(3)
            }
            .pickerStyle(.segmented)
            switch tab {
            case 0: QuranPathList()
            case 1: AllSurasList()
            case 2: BookmarksList()
            case 4: JuzList()
            default: QuranWordsList()
            }
            SourceNote()
        }
    }
}

struct SourceNote: View {
    var body: some View {
        let q = Catalog.shared.quran.source
        (Text("Источники. ").bold() + Text("\(q["text"] ?? ""). \(q["license"] ?? ""). \(q["translation"] ?? "") \(q["verification"] ?? "") Аудио — записи чтецов с alquran.cloud (cdn.islamic.network); записи принадлежат чтецам и используются в учебных целях."))
            .font(.caption).foregroundStyle(Palette.ink2)
            .glassCard(18, padding: 14)
    }
}

struct QuranPathList: View {
    var body: some View {
        let s = Store.shared.state
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Мой путь к Корану").font(.title3.weight(.bold))
                Spacer()
                Text("رِحْلَتِي مَعَ الْقُرْآن").font(Fonts.ar(16)).foregroundStyle(Palette.ink2)
            }
            Text("Сначала пройдите программу чтения (буквы → огласовки → правила) и основы таджвида — тогда этот путь пойдёт легко.")
                .font(.footnote).foregroundStyle(Palette.ink2)
            VStack(spacing: 0) {
                ForEach(Array(Courses.stages.enumerated()), id: \.offset) { i, st in
                    if i > 0 { ListRowDivider() }
                    let route: Route = i < 4 ? .quranStage(st.id) : i == 4 ? .shortSuras : .sura(1, mode: i == 5 ? .hints : .memorize)
                    NavRow(route: route) {
                        ZStack {
                            Circle().fill(s.isDone(st.id) ? Palette.green : Palette.mintSoft)
                            if s.isDone(st.id) { Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(.white) }
                            else { Text("\(i + 1)").font(.headline).foregroundStyle(Palette.accent) }
                        }
                        .frame(width: 38, height: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(st.title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                            Text(st.text).font(.caption).foregroundStyle(Palette.ink2).lineLimit(2)
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 11)
                }
            }
            .glassCard(20, padding: 0)
        }
    }
}

struct SuraRow: View {
    let n: Int
    var body: some View {
        let c = Catalog.shared
        if let m = c.suraMeta(n) {
            NavRow(route: .sura(n)) {
                Text("\(n)").font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(Palette.accent)
                    .frame(width: 38, height: 38)
                    .background(RoundedRectangle(cornerRadius: 11).fill(Palette.mintSoft).rotationEffect(.degrees(45)).scaleEffect(0.78))
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.suraTitle(n)).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                    Text("\(m.ayahs) \(plural(m.ayahs, "аят", "аята", "аятов")) · \(m.meccan ? "мекканская" : "мединская")\(c.quran.suras[String(n)] != nil ? " · с транслитерацией" : "")")
                        .font(.caption).foregroundStyle(Palette.ink2)
                }
                Spacer(minLength: 6)
                Text(m.arabic.replacingOccurrences(of: "سُورَةُ ", with: "")).font(Fonts.quran(20)).foregroundStyle(Palette.ink)
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
        }
    }
}

struct AllSurasList: View {
    @State private var q = ""
    @State private var juz: Int? = nil
    var body: some View {
        let c = Catalog.shared
        let j = juz.map { Juz.all[$0 - 1] }
        let list = c.quran.list.filter { m in
            (j == nil || (j!.start.s...j!.end.s).contains(m.number)) &&
            (q.isEmpty || String(m.number) == q.trimmingCharacters(in: .whitespaces) || m.latin.lowercased().contains(q.lowercased())
             || m.arabic.contains(q) || c.suraTitle(m.number).lowercased().contains(q.lowercased()))
        }
        VStack(alignment: .leading, spacing: 10) {
            Text("Все 114 сур, 6236 аятов — текст Tanzil (Усмани) и перевод смыслов Саблукова. У \(c.quran.suras.count) сур пути к Корану есть учебная транслитерация.")
                .font(.footnote).foregroundStyle(Palette.ink2)
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(Palette.ink2)
                TextField("Номер или название суры", text: $q).textInputAutocapitalization(.never)
                if !q.isEmpty { Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Palette.ink2) }.accessibilityLabel("Очистить") }
            }
            .padding(.horizontal, 14).frame(height: 44)
            .glassCapsule()

            HStack {
                Text("Джузы").font(.headline)
                Spacer()
                if juz != nil { Button("Все суры") { withAnimation { juz = nil } }.font(.subheadline.weight(.semibold)) }
            }
            JuzPicker(selected: $juz)
            if let j {
                NavigationLink(value: Route.juz(j.n)) {
                    HStack(spacing: 12) {
                        JuzBadge(n: j.n, on: true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Джуз \(j.n) целиком").font(.headline).foregroundStyle(Palette.ink)
                            Text("\(c.suraTitle(j.start.s)) \(j.start.s):\(j.start.a) — \(c.suraTitle(j.end.s)) \(j.end.s):\(j.end.a) · \(j.ayahCount) аятов")
                                .font(.caption).foregroundStyle(Palette.ink2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Palette.ink2.opacity(0.6))
                    }
                    .glassCard(20, interactive: true, padding: 12)
                }
                .buttonStyle(.plain)
            }
            LazyVStack(spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.element.number) { i, m in
                    if i > 0 { ListRowDivider() }
                    SuraRow(n: m.number)
                }
            }
            .glassCard(20, padding: 0)
            if list.isEmpty { Notice(text: "Ничего не нашлось.") }
        }
    }
}

/// Все 30 джузов списком: откуда и докуда, сколько аятов.
struct JuzList: View {
    var body: some View {
        let c = Catalog.shared
        VStack(alignment: .leading, spacing: 10) {
            Text("Коран делится на 30 равных частей — джузов. Нажмите на джуз, чтобы читать его или слушать целиком.")
                .font(.footnote).foregroundStyle(Palette.ink2)
            LazyVStack(spacing: 0) {
                ForEach(Juz.all) { j in
                    if j.n > 1 { ListRowDivider() }
                    NavRow(route: .juz(j.n)) {
                        JuzBadge(n: j.n)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Джуз \(j.n)").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                            Text("\(c.suraTitle(j.start.s)) \(j.start.s):\(j.start.a) — \(c.suraTitle(j.end.s)) \(j.end.s):\(j.end.a)")
                                .font(.caption).foregroundStyle(Palette.ink2).lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        Text("\(j.ayahCount)").font(.caption.monospacedDigit()).foregroundStyle(Palette.ink2)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .accessibilityIdentifier("juz-row-\(j.n)")
                }
            }
            .glassCard(20, padding: 0)
        }
    }
}

/// Номер джуза в ромбе.
struct JuzBadge: View {
    let n: Int
    var on = false
    var body: some View {
        Text("\(n)").font(.subheadline.weight(.bold).monospacedDigit())
            .foregroundStyle(on ? .white : Palette.accent)
            .frame(width: 40, height: 40)
            .background(RoundedRectangle(cornerRadius: 11).fill(on ? Palette.green : Palette.mintSoft).rotationEffect(.degrees(45)).scaleEffect(0.78))
    }
}

/// Лента из 30 джузов: нажатие фильтрует суры.
struct JuzPicker: View {
    @Binding var selected: Int?
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(1...30, id: \.self) { n in
                        Button {
                            Haptic.tap()
                            withAnimation(.snappy) { selected = selected == n ? nil : n }
                        } label: {
                            Text("\(n)").font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(selected == n ? .white : Palette.ink)
                                .frame(width: 44, height: 44)
                                .background { if selected == n { Circle().fill(Palette.green) } }
                                .glassCapsule(tint: selected == n ? Palette.green : nil, interactive: true)
                        }
                        .buttonStyle(.plain)
                        .id(n)
                        .accessibilityLabel("Джуз \(n)")
                        .accessibilityAddTraits(selected == n ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
            .onAppear { if let s = selected { proxy.scrollTo(s, anchor: .center) } }
        }
    }
}

/// Джуз: состав, слушать целиком, читать по сурам.
struct JuzView: View {
    let n: Int
    var body: some View {
        let c = Catalog.shared
        let j = Juz.all[max(0, min(29, n - 1))]
        let rec = Recitation.shared
        let st = Store.shared.state.settings
        let playingThis = rec.juz == j.n && rec.status != .idle
        Screen(title: "Джуз \(j.n)", large: false) {
            VStack(spacing: 6) {
                Text("الْجُزْءُ \(arabicDigits(j.n))").font(Fonts.quran(30)).foregroundStyle(Palette.ink)
                Text("\(j.ayahCount) аятов · \(j.segments.count) \(plural(j.segments.count, "сура", "суры", "сур"))").font(.footnote).foregroundStyle(Palette.ink2)
            }
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        Haptic.tap()
                        if playingThis { rec.toggle() } else { rec.playJuz(j, reciter: st.reciter, rate: st.quranRate, repeatAyah: st.ayahRepeat) }
                    } label: {
                        HStack(spacing: 8) {
                            if playingThis && rec.status == .loading { ProgressView().tint(.white) }
                            else { Image(systemName: playingThis && rec.status == .playing ? "pause.fill" : "play.fill") }
                            Text(playingThis ? (rec.status == .playing ? "Пауза" : "Продолжить") : "Слушать джуз")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("play-juz")
                    if playingThis { GlassIconButton(icon: "stop.fill", size: 48) { rec.stop() }.accessibilityLabel("Остановить") }
                }
                if playingThis, let s = rec.sura {
                    Label("\(c.suraTitle(s)) · \(rec.ayahLabel)", systemImage: "waveform").font(.footnote).foregroundStyle(Palette.accent)
                }
                Text("Чтец: \(c.reciter(st.reciter).ru). Суры звучат подряд до конца джуза.").font(.caption).foregroundStyle(Palette.ink2)
            }
            .glassCard(24)

            SectionTitle(title: "Состав")
            VStack(spacing: 0) {
                ForEach(Array(j.segments.enumerated()), id: \.offset) { i, seg in
                    if i > 0 { ListRowDivider() }
                    NavRow(route: .sura(seg.s, ayah: seg.from > 1 ? seg.from : nil)) {
                        Text("\(seg.s)").font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(Palette.accent).frame(width: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.suraTitle(seg.s)).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                            let full = seg.from == 1 && seg.to == c.ayahCount(seg.s)
                            Text(full ? "вся сура · \(seg.to) \(plural(seg.to, "аят", "аята", "аятов"))" : "аяты \(seg.from)–\(seg.to)")
                                .font(.caption).foregroundStyle(Palette.ink2)
                        }
                        Spacer(minLength: 6)
                        Text((c.suraMeta(seg.s)?.arabic ?? "").replacingOccurrences(of: "سُورَةُ ", with: "")).font(Fonts.quran(18)).foregroundStyle(Palette.ink)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 10)
                }
            }
            .glassCard(20, padding: 0)

            HStack {
                if n > 1 { NavigationLink(value: Route.juz(n - 1)) { Label("Джуз \(n - 1)", systemImage: "chevron.left") }.buttonStyle(SecondaryButtonStyle(full: false)) }
                Spacer()
                if n < 30 { NavigationLink(value: Route.juz(n + 1)) { Text("Джуз \(n + 1) ›") }.buttonStyle(SecondaryButtonStyle(full: false)) }
            }
        }
        .onAppear { Router.shared.readingJuz = n }
        .onDisappear { if Router.shared.readingJuz == n { Router.shared.readingJuz = nil } }
    }
    private func arabicDigits(_ n: Int) -> String {
        String(String(n).map { Character(UnicodeScalar(0x0660 + Int(String($0))!)!) })
    }
}

struct BookmarksList: View {
    var body: some View {
        let s = Store.shared.state
        let items = (s.bookmarks + s.favAyat).uniqued()
        if items.isEmpty {
            Notice(text: "Закладок пока нет. В режиме чтения нажмите звёздочку у аята.")
        } else {
            VStack(spacing: 10) {
                ForEach(items, id: \.self) { ref in
                    let p = ref.split(separator: ":").compactMap { Int($0) }
                    if p.count == 2, let t = Catalog.shared.sura(p[0]), let ayah = t.ayat[safe: p[1] - 1] {
                        NavigationLink(value: Route.sura(p[0], ayah: p[1])) {
                            VStack(alignment: .trailing, spacing: 8) {
                                HStack {
                                    Image(systemName: "star.fill").font(.caption).foregroundStyle(Palette.gold)
                                    Text("\(Catalog.shared.suraTitle(p[0])) \(p[0]):\(p[1])").font(.caption).foregroundStyle(Palette.ink2)
                                    Spacer()
                                }
                                ArabicText(text: ayah, size: 24, quran: true, align: .trailing).frame(maxWidth: .infinity, alignment: .trailing)
                                    .lineLimit(3)
                            }
                            .glassCard(20, interactive: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct QuranWordsList: View {
    var body: some View {
        let c = Catalog.shared
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Понимай Коран").font(.title3.weight(.bold))
                Spacer()
                Text("افْهَمِ الْقُرْآن").font(Fonts.ar(16)).foregroundStyle(Palette.ink2)
            }
            Text(c.qwords.note).font(.footnote).foregroundStyle(Palette.ink2)
            Text("Тесты — это шаги 1 и 2 «Моего пути»: результат засчитывается там же.").font(.caption).foregroundStyle(Palette.ink2)
            HStack(spacing: 10) {
                NavigationLink(value: Route.quranStage("qp-1")) { Text("Тест: значения") }.buttonStyle(PrimaryButtonStyle())
                NavigationLink(value: Route.quranStage("qp-2")) { Text("Тест: найти в аяте") }.buttonStyle(SecondaryButtonStyle())
            }
            LazyVStack(spacing: 0) {
                ForEach(Array(c.qwords.words.enumerated()), id: \.element.id) { i, w in
                    if i > 0 { ListRowDivider() }
                    NavRow(route: .sura(w.s, ayah: w.a)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(w.ru).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                            Text("корень \(w.root) · \(w.s):\(w.a) · \(w.tr)").font(.caption).foregroundStyle(Palette.ink2)
                        }
                        Spacer(minLength: 6)
                        ArabicText(text: w.ar, size: 24)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 9)
                }
            }
            .glassCard(20, padding: 0)
        }
    }
}

struct ShortSurasView: View {
    var body: some View {
        Screen(title: "Короткие суры") {
            Text("Начните с Аль-Фатихи и сур 30-го джуза. Все 30 джузов — в разделе Коран → «Джузы».").font(.footnote).foregroundStyle(Palette.ink2)
            VStack(spacing: 0) {
                ForEach(Array(Courses.pathSuras.enumerated()), id: \.offset) { i, n in
                    if i > 0 { ListRowDivider() }
                    SuraRow(n: n)
                }
            }
            .glassCard(20, padding: 0)
        }
        .onAppear { Store.shared.completeLesson("qp-5", score: 100) }
    }
}

struct QuranStageView: View {
    let id: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        if let st = Courses.stages.first(where: { $0.id == id }) {
            Screen(title: st.title, large: false) {
                Text(st.text).font(.footnote).foregroundStyle(Palette.ink2)
                QuizRunner(make: { var r = RNG(); return Courses.stageExercises(id, &r) }, lessonId: id) { closeScreen(dismiss) }
            }
            .toolbar(.hidden, for: .tabBar)
        } else {
            Screen(title: "Этап") { Notice(text: "Этап не найден.") }
        }
    }
}

// MARK: - Чтение суры

enum TajweedPalette {
    /// Учебная разметка — приглушённые цвета в гармонии с палитрой.
    static let colors: [String: Color] = [
        "izhar": Color(hex: 0x2F6252), "idgham": Color(hex: 0x4E8C74), "iqlab": Color(hex: 0xB3604F), "ikhfa": Color(hex: 0xA9812F),
        "ghunna": Color(hex: 0xC09449), "qalqala": Color(hex: 0x3E7C74), "madd": Color(hex: 0x9C6B3E), "tafkhim": Color(hex: 0x24493D),
        "tarqiq": Color(hex: 0x7E8F87), "waqf": Color(hex: 0x8A6A2A), "rasm": Color(hex: 0x5D625F),
    ]
}

struct SuraReaderView: View {
    let n: Int
    var focusAyah: Int?
    var mode: ReaderMode?

    @State private var showTr: Bool
    @State private var showRu: Bool
    @State private var focus = false
    @State private var memorize: Bool
    @State private var hidePct = 50
    @State private var tj = false
    @State private var peek: Set<Int> = []
    @State private var active: Int
    @State private var showSettings = false
    @Environment(\.openURL) private var openURL

    init(n: Int, focusAyah: Int? = nil, mode: ReaderMode? = nil) {
        self.n = n; self.focusAyah = focusAyah; self.mode = mode
        _showTr = State(initialValue: mode == nil)
        _showRu = State(initialValue: mode != .memorize && Store.shared.state.settings.showTranslation)
        _memorize = State(initialValue: mode == .memorize)
        _active = State(initialValue: focusAyah ?? 1)
    }

    var body: some View {
        let c = Catalog.shared
        let rec = Recitation.shared
        if let meta = c.suraMeta(n), let t = c.sura(n) {
            let marks = c.tjExamples(sura: n)
            let st = Store.shared.state
            let reciter = c.reciter(st.settings.reciter)
            let hasTr = t.tr != nil
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        // Шапка
                        VStack(spacing: 6) {
                            Text(meta.arabic).font(Fonts.quran(30)).foregroundStyle(Palette.ink)
                            Text("Сура \(n) · \(meta.ayahs) \(plural(meta.ayahs, "аят", "аята", "аятов")) · \(meta.meccan ? "мекканская" : "мединская") · джуз \(Self.juzLabel(n))")
                                .font(.footnote).foregroundStyle(Palette.ink2)
                        }
                        .frame(maxWidth: .infinity)

                        // Режимы
                        ScrollView(.horizontal) {
                            GlassGroup(spacing: 8) {
                                HStack(spacing: 8) {
                                    if hasTr { toggle("Транслитерация", $showTr) }
                                    toggle("Перевод", $showRu)
                                    if !marks.isEmpty { toggle("Таджвид", $tj) }
                                    toggle("Фокус", $focus)
                                    toggle("Заучивание", $memorize)
                                    Button { openURL(URL(string: "https://quran.com/\(n)?translations=45")!) } label: {
                                        Label("Перевод Кулиева", systemImage: "arrow.up.right").font(.subheadline.weight(.medium))
                                            .foregroundStyle(Palette.accent).padding(.horizontal, 14).padding(.vertical, 8).glassCapsule(interactive: true)
                                    }.buttonStyle(.plain)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                        .scrollIndicators(.hidden)

                        QuranPlayerPanel(sura: n, start: active, showSettings: $showSettings)

                        if memorize {
                            HStack {
                                Text("Скрыть слова:").font(.footnote)
                                Picker("", selection: $hidePct) { ForEach([25, 50, 75, 100], id: \.self) { Text("\($0)%").tag($0) } }
                                    .pickerStyle(.segmented)
                            }
                            Text("Нажмите на скрытое слово, чтобы проверить себя.").font(.caption).foregroundStyle(Palette.ink2)
                        }
                        if tj { Text("Подсвечены учебные примеры из курса таджвида (\(marks.count)). Разметка — учебная, в тексте Корана её нет.").font(.caption).foregroundStyle(Palette.ink2) }
                        if !hasTr { Text("Для этой суры пока нет учебной транслитерации — читайте по арабскому тексту и сверяйтесь с чтецом.").font(.caption).foregroundStyle(Palette.ink2) }

                        if let b = t.bismillah {
                            VStack(spacing: 4) {
                                ArabicText(text: b, size: 30, quran: true)
                                if showTr && hasTr { Text(hint(c.quran.bismillahTr)).font(.footnote.italic()).foregroundStyle(Palette.accent) }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                        }

                        ForEach(Array(t.ayat.enumerated()), id: \.offset) { i, a in
                            let num = i + 1
                            let sounding = rec.sura == n && rec.ayah == num && rec.status != .idle && rec.status != .error
                            AyahRow(sura: n, num: num, text: a, tr: t.tr?[safe: i].map(hint), ru: t.ru[safe: i],
                                    showTr: showTr, showRu: showRu, memorize: memorize, hidePct: hidePct,
                                    marks: tj ? marks.filter { $0.a == num } : [],
                                    sounding: sounding, dim: focus && active != num && !sounding,
                                    byAyah: reciter.byAyah, peek: peek.contains(num),
                                    onPeek: { if peek.contains(num) { peek.remove(num) } else { peek.insert(num) } },
                                    onTap: { active = num; Store.shared.setLastRead(n, num) })
                                .id(num)
                        }

                        HStack {
                            if n > 1 { NavigationLink(value: Route.sura(n - 1)) { Label(c.suraTitle(n - 1), systemImage: "chevron.left").lineLimit(1) }.buttonStyle(SecondaryButtonStyle(full: false)) }
                            Spacer()
                            if n < 114 { NavigationLink(value: Route.sura(n + 1)) { Text("\(c.suraTitle(n + 1)) ›").lineLimit(1) }.buttonStyle(SecondaryButtonStyle(full: false)) }
                        }
                        Text("Перевод смыслов — Г. С. Саблуков (1878): это перевод смыслов, а не сам Коран; язык XIX века. Перевод Э. Кулиева — по ссылке на Quran.com (охраняется авторским правом). Транслитерация — учебная подсказка; читайте по арабскому тексту и сверяйтесь с чтецом.")
                            .font(.caption).foregroundStyle(Palette.ink2)
                    }
                    .padding(16)
                    .padding(.bottom, 20)
                }
                .scrollIndicators(.hidden)
                .background(AppBackground())
                .onAppear {
                    Router.shared.readingSura = n
                    if let f = focusAyah { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { withAnimation { proxy.scrollTo(f, anchor: .center) } } }
                    if mode == .hints { Store.shared.completeLesson("qp-6", score: 100) }
                    if mode == .memorize { Store.shared.completeLesson("qp-7", score: 100) }
                }
                .onChange(of: rec.ayah) { _, a in
                    guard rec.sura == n, let a, a > 0 else { return }
                    Store.shared.setLastRead(n, a)
                    if rec.status == .playing || rec.status == .loading { withAnimation(.easeInOut) { proxy.scrollTo(a, anchor: .center) } }
                }
            }
            .navigationTitle(c.suraTitle(n))
            .navigationBarTitleDisplayMode(.inline)
            .onDisappear { if Router.shared.readingSura == n { Router.shared.readingSura = nil } }
            .sheet(isPresented: $showSettings) { PlayerSettingsSheet(sura: n, start: active).presentationDetents([.medium, .large]) }
        } else {
            Screen(title: "Сура") { Notice(text: "Сура не найдена.") }
        }
    }

    static func juzLabel(_ s: Int) -> String {
        let a = Juz.of(s, 1), b = Juz.of(s, Catalog.shared.ayahCount(s))
        return a == b ? "\(a)" : "\(a)–\(b)"
    }

    private func hint(_ s: String) -> String { Store.shared.state.settings.translit == "ru" ? Arabic.latToRu(s) : s }

    private func toggle(_ t: String, _ b: Binding<Bool>) -> some View {
        Button { Haptic.tap(); withAnimation(.snappy) { b.wrappedValue.toggle() } } label: {
            Text(t).font(.subheadline.weight(.medium))
                .foregroundStyle(b.wrappedValue ? .white : Palette.ink)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background { if b.wrappedValue { Capsule().fill(Palette.green) } }
                .glassCapsule(tint: b.wrappedValue ? Palette.green : nil, interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(b.wrappedValue ? .isSelected : [])
    }
}

struct AyahRow: View {
    let sura: Int, num: Int, text: String
    let tr: String?, ru: String?
    let showTr: Bool, showRu: Bool, memorize: Bool, hidePct: Int
    let marks: [TjExample]
    let sounding: Bool, dim: Bool, byAyah: Bool, peek: Bool
    var onPeek: () -> Void
    var onTap: () -> Void

    var body: some View {
        let ref = "\(sura):\(num)"
        let bm = Store.shared.state.bookmarks.contains(ref)
        let rec = Recitation.shared
        let playingHere = sounding && rec.status == .playing
        let loadingHere = sounding && rec.status == .loading
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                AyahNumber(n: num, active: sounding)
                if let jz = Juz.startsAt(sura, num) { Chip(text: "Джуз \(jz)", icon: "bookmark", tone: .gold) }
                Spacer()
                Button { Haptic.tap(); Store.shared.toggleBookmark(ref) } label: {
                    Image(systemName: bm ? "star.fill" : "star").foregroundStyle(bm ? Palette.gold : Palette.ink2)
                        .frame(width: 36, height: 36).glassCapsule(interactive: true)
                }
                .buttonStyle(.plain).accessibilityLabel("Закладка")
                if byAyah {
                    Button {
                        Haptic.tap(); onTap()
                        if loadingHere { return }
                        if playingHere { Recitation.shared.stop() }
                        else {
                            let s = Store.shared.state.settings
                            Recitation.shared.play(reciter: s.reciter, sura: sura, .init(from: num, single: true, repeatAyah: s.ayahRepeat, rate: s.quranRate))
                        }
                    } label: {
                        Group {
                            if loadingHere { ProgressView().tint(Palette.accent) }
                            else { Image(systemName: playingHere ? "stop.fill" : "play.fill").foregroundStyle(playingHere ? .white : Palette.accent) }
                        }
                        .frame(width: 36, height: 36)
                        .background { if playingHere { Circle().fill(Palette.green) } }
                        .glassCapsule(tint: playingHere ? Palette.green : nil, interactive: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(playingHere ? "Остановить" : "Слушать аят")
                }
            }
            Group {
                if memorize {
                    HiddenAyah(text: text, hideFrom: Int((Double(text.split(separator: " ").count) * (1 - Double(hidePct) / 100)).rounded()))
                } else {
                    Text(ayahAttributed)
                        .font(Fonts.quran(30))
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.trailing)
                        .lineSpacing(14)
                        .environment(\.layoutDirection, .rightToLeft)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let tr {
                if showTr { Text(tr).font(.subheadline.italic()).foregroundStyle(Palette.accent) }
                else if !memorize {
                    Button(action: onPeek) {
                        Text(peek ? tr : "Показать транслитерацию").font(.footnote.italic()).foregroundStyle(Palette.accent)
                    }.buttonStyle(.plain)
                }
            }
            if showRu, let ru { Text(ru).font(.subheadline).foregroundStyle(Palette.ink2).fixedSize(horizontal: false, vertical: true) }
            ForEach(marks, id: \.self) { m in
                (Text(m.frag).font(Fonts.quran(18)).foregroundColor(TajweedPalette.colors[m.rule] ?? Palette.accent) + Text(" — ") + Text(Rich.attributed(m.note)))
                    .font(.caption).foregroundStyle(Palette.ink2)
            }
        }
        .glassCard(22, tint: sounding ? Palette.mint.opacity(0.45) : nil)
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Palette.green.opacity(sounding ? 0.6 : 0), lineWidth: 1.5))
        .opacity(dim ? 0.4 : 1)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .animation(.easeInOut(duration: 0.25), value: sounding)
    }

    /// Аят с учебной подсветкой таджвида (сам текст не меняется).
    var ayahAttributed: AttributedString {
        var a = AttributedString(text)
        for m in marks {
            let frag = m.frag.precomposedStringWithCanonicalMapping
            if let r = a.range(of: frag) {
                let col = TajweedPalette.colors[m.rule] ?? Palette.accent
                a[r].foregroundColor = col
                a[r].backgroundColor = col.opacity(0.13)
            }
        }
        return a
    }
}

struct AyahNumber: View {
    let n: Int
    var active = false
    var body: some View {
        ZStack {
            Image(systemName: "seal.fill").font(.system(size: 34)).foregroundStyle(active ? Palette.green : Palette.mintSoft)
            Text("\(n)").font(.caption.weight(.bold).monospacedDigit()).foregroundStyle(active ? .white : Palette.accent)
        }
        .accessibilityLabel("Аят \(n)")
    }
}

/// Режим заучивания: слова, начиная с hideFrom, скрыты; нажатие открывает слово.
struct HiddenAyah: View {
    let text: String
    let hideFrom: Int
    @State private var open: Set<Int> = []
    var body: some View {
        let words = text.split(separator: " ").map(String.init)
        FlowLayout(spacing: 8, lineSpacing: 10) {
            ForEach(Array(words.enumerated()), id: \.offset) { i, w in
                let hidden = i >= hideFrom && !open.contains(i)
                Text(w).font(Fonts.quran(28))
                    .foregroundStyle(hidden ? .clear : Palette.ink)
                    .padding(.horizontal, hidden ? 4 : 0)
                    .background { if hidden { RoundedRectangle(cornerRadius: 8).fill(Palette.mint.opacity(0.55)) } }
                    .onTapGesture { if hidden { Haptic.tap(); withAnimation { _ = open.insert(i) } } }
                    .accessibilityLabel(hidden ? "Скрытое слово, нажмите чтобы показать" : w)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

/// Простой перенос элементов по строкам (учитывает направление письма).
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, lineH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > w && x > 0 { x = 0; y += lineH + lineSpacing; lineH = 0 }
            x += sz.width + spacing; lineH = max(lineH, sz.height)
        }
        return CGSize(width: w, height: y + lineH)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = b.minX, y = b.minY, lineH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > b.maxX && x > b.minX { x = b.minX; y += lineH + lineSpacing; lineH = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing; lineH = max(lineH, sz.height)
        }
    }
}

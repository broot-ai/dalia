import SwiftUI

/// Урок = последовательность шагов: короткое повторение → объяснение → примеры с озвучкой →
/// упражнения → итог. Ошибки повторяются в конце урока и попадают в интервальное повторение.
struct LessonView: View {
    let id: String
    @Environment(\.dismiss) private var dismiss

    enum Step: Hashable {
        case card(Card), letter(Letter), hamza, mark(String), long, rule(String), reading, zones, words([String])
        case ex(Exercise, retry: Bool)
    }

    @State private var steps0: [Step] = []
    @State private var extra: [Step] = []
    @State private var i = 0
    @State private var right = 0
    @State private var total = 0
    @State private var answered = Set<UUID>()
    @State private var done = false
    @State private var resumed = 0
    @State private var started = Date()
    @State private var built = false

    private var lesson: Lesson? { Catalog.shared.lessonById[id] }
    private var steps: [Step] { steps0 + extra }

    var body: some View {
        Group {
            if let lesson {
                if done { summary(lesson) } else { content(lesson) }
            } else {
                Screen(title: "Урок") { Notice(text: "Урок не найден.") }
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .navigationBarBackButtonHidden(!done)
        .onAppear { if !built { build() } }
    }

    // MARK: Построение

    private func build() {
        guard let l = lesson else { return }
        steps0 = Self.buildSteps(l, tts: Speech.shared.hasArabicVoice)
        let pos = Store.shared.state.lessonPos
        let start = (pos?.id == id && (pos?.step ?? 0) > 0 && (pos?.step ?? 0) < steps0.count) ? pos!.step : 0
        i = start; resumed = start
        extra = []; right = 0; total = 0; answered = []; done = false; started = Date(); built = true
    }

    static func buildSteps(_ l: Lesson, tts: Bool) -> [Step] {
        let c = Catalog.shared
        var steps: [Step] = []
        var r = RNG()
        // Короткое повторение прошлого: 2 элемента с ошибками или «пора повторить»
        if let idx = c.allLessons.firstIndex(where: { $0.id == l.id }), idx > 1 {
            let s = Store.shared.state
            let due = s.srs.filter { $0.value.isDue }.sorted { $0.value.due < $1.value.due }.map(\.key)
            let pool = (s.mistakes.map(\.key) + due).uniqued()
            var warm: [Exercise] = []
            for k in pool { if let e = Exercises.forKey(k, &r) { warm.append(e) }; if warm.count == 2 { break } }
            if !warm.isEmpty {
                steps.append(.card(Card(title: "Сначала — короткое повторение", text: "Два вопроса по прошлым урокам, чтобы освежить память.", ar: nil)))
                steps += warm.map { Step.ex($0, retry: false) }
            }
        }
        steps += (l.cards ?? []).map { Step.card($0) }
        for ch in l.letters ?? [] {
            if let L = c.letterByChar[ch] { steps.append(.letter(L)) } else if ch == "ء" { steps.append(.hamza) }
        }
        steps += (l.vowels ?? []).map { Step.mark($0) }
        if l.kind == "long" { steps.append(.long) }
        steps += (l.rules ?? []).map { Step.rule($0) }
        if l.kind == "makharij" { steps.append(.zones) }
        if !(l.reading ?? []).isEmpty { steps.append(.reading) }

        var exs: [Exercise] = []
        if l.kind == "intro" {
            exs = (l.quiz ?? []).enumerated().map { Exercises.quizEx($0.element, type: "quiz", key: "Q:\(l.id):\($0.offset)", &r) }
        } else if l.kind == "words" {
            let pool = c.words.filter { (l.wordCats ?? []).contains($0.cat) && $0.pos == "n" }
            let chosen = pool.sampleR(30, &r)
            steps.append(.words(chosen.map(\.id)))
            exs = chosen.sampleR(12, &r).enumerated().map { $0.offset % 2 == 1 ? Exercises.meaningToWord($0.element, pool, &r) : Exercises.wordToMeaning($0.element, pool, &r) }
        } else {
            exs = Exercises.forLesson(l, n: l.kind == "makharij" ? 8 : 10, tts: tts, rng: r)
        }
        steps += exs.map { Step.ex($0, retry: false) }
        return steps
    }

    // MARK: Ход урока

    private func next() {
        guard let l = lesson else { return }
        if i + 1 < steps.count {
            withAnimation(.easeInOut(duration: 0.25)) { i += 1 }
            if i < steps0.count { Store.shared.setLessonPos(l.id, step: i, total: steps0.count) }
        } else {
            finish(l)
        }
    }
    private func finish(_ l: Lesson) {
        let score = total > 0 ? Int((Double(right) / Double(total) * 100).rounded()) : 100
        Store.shared.completeLesson(l.id, score: score)
        Store.shared.addXp(10 + right * 2)
        Store.shared.addTime(Int(Date().timeIntervalSince(started)))
        Haptic.success()
        withAnimation { done = true }
    }
    private func record(_ ex: Exercise, ok: Bool, retry: Bool) {
        guard let l = lesson else { return }
        if !retry && !answered.contains(ex.id) {
            answered.insert(ex.id)
            total += 1
            if ok { right += 1 }
        }
        if let k = ex.srsKey { Store.shared.grade(k, ok ? (retry ? 3 : 4) : 1, label: ex.label, lessonId: l.id) }
        if !ok && !retry { extra.append(.ex(ex, retry: true)) }
    }

    @ViewBuilder private func content(_ l: Lesson) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Color.clear.frame(height: 0).id("top")
                    SessionTopBar(value: steps.isEmpty ? 0 : Double(i) / Double(steps.count), counter: "\(min(i + 1, max(1, steps.count)))/\(steps.count)") {
                        dismiss()
                    }
                    HStack(spacing: 4) {
                        Text(Catalog.shared.unitOfLesson[l.id]?.title ?? "").foregroundStyle(Palette.accent)
                        Text("·").foregroundStyle(Palette.ink2)
                        RichText(l.title).foregroundStyle(Palette.ink2)
                    }
                    .font(.footnote).lineLimit(1)
                    if resumed > 0 && i == resumed {
                        HStack {
                            Text("Продолжаем с шага \(resumed + 1).").font(.footnote)
                            Spacer()
                            Button("Начать сначала") { Store.shared.setLessonPos(l.id, step: 0, total: steps0.count); resumed = 0; i = 0 }
                                .font(.footnote.weight(.semibold))
                        }
                        .padding(12).background(RoundedRectangle(cornerRadius: 14).fill(Palette.mintSoft))
                    }
                    if i < steps.count {
                        switch steps[i] {
                        case let .ex(ex, retry):
                            if retry { Chip(text: "Повтор ошибки", icon: "arrow.uturn.backward", tone: .gold) }
                            ExerciseView(ex: ex, onAnswer: { record(ex, ok: $0, retry: retry) }, onNext: next)
                                .id("ex-\(i)")
                        default:
                            StepCard(step: steps[i], lesson: l).id("step-\(i)")
                            Button("Дальше", action: next).buttonStyle(PrimaryButtonStyle())
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .onChange(of: i) { _, _ in withAnimation { proxy.scrollTo("top", anchor: .top) } }
        }
    }

    @ViewBuilder private func summary(_ l: Lesson) -> some View {
        let score = total > 0 ? Int((Double(right) / Double(total) * 100).rounded()) : 100
        let nxt = Catalog.shared.nextLesson(after: l.id)
        ScrollView {
            VStack(spacing: 18) {
                Image(systemName: score >= 90 ? "star.circle.fill" : score >= 70 ? "sparkles" : "leaf.circle.fill")
                    .font(.system(size: 64)).foregroundStyle(score >= 70 ? Palette.gold : Palette.mint)
                    .symbolEffect(.bounce, value: done)
                    .padding(.top, 30)
                Text("Урок пройден").font(.largeTitle.weight(.bold)).foregroundStyle(Palette.ink)
                RichText(l.title).foregroundStyle(Palette.ink2)
                HStack(spacing: 10) {
                    StatTile(value: "\(score)%", label: "точность")
                    StatTile(value: "\(right)/\(total)", label: "с первой попытки")
                    StatTile(value: "+\(10 + right * 2)", label: "XP", icon: "sparkle", iconTint: Palette.goldInk)
                }
                if score < 70 && total > 0 {
                    Notice(text: "Точность ниже 70%. Советуем пройти урок ещё раз или открыть «Мои ошибки» — так материал закрепится лучше. Следующий урок всё равно доступен.", tone: .gold)
                } else {
                    Text("Ошибки попали в повторение — Dália напомнит о них в нужный момент.").font(.footnote).foregroundStyle(Palette.ink2).multilineTextAlignment(.center)
                }
                VStack(spacing: 10) {
                    if let nxt {
                        NavigationLink(value: Route.lesson(nxt.id)) { Text("Дальше: \(nxt.title)").lineLimit(1) }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    Button { build() } label: { Label("Пройти ещё раз", systemImage: "arrow.clockwise") }
                        .buttonStyle(SecondaryButtonStyle())
                    Button("Закрыть") { dismiss() }.font(.headline).tint(Palette.accent).padding(.top, 4)
                }
            }
            .padding(20)
        }
        .background(AppBackground())
    }
}

// MARK: - Шаги-объяснения

struct StepCard: View {
    let step: LessonView.Step
    let lesson: Lesson
    @State private var zone = "throat"

    var body: some View {
        let c = Catalog.shared
        switch step {
        case .card(let card):
            VStack(alignment: .leading, spacing: 12) {
                Text(card.title).font(.title2.weight(.bold)).foregroundStyle(Palette.ink)
                RichText(card.text).font(.body).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
                if let ar = card.ar { ArabicText(text: ar, size: 40).frame(maxWidth: .infinity) }
            }
            .glassCard(24, padding: 20)
        case .letter(let l):
            LetterIntroCard(l: l)
        case .hamza:
            HamzaCard()
        case .mark(let id):
            if let m = c.markById[id] {
                VStack(alignment: .leading, spacing: 12) {
                    HStack { Text(m.nameRu).font(.title2.weight(.bold)); Spacer(); Text(m.nameAr).font(Fonts.ar(20)).foregroundStyle(Palette.ink2) }
                    VStack(spacing: 8) {
                        ArabicText(text: m.example, size: 72)
                        SpeakButton(text: m.example, label: "Слушать")
                    }
                    .frame(maxWidth: .infinity)
                    RichText(m.explain).fixedSize(horizontal: false, vertical: true)
                }
                .glassCard(24, padding: 20)
            }
        case .long:
            VStack(alignment: .leading, spacing: 12) {
                Text("Краткий и долгий гласный").font(.title2.weight(.bold))
                ForEach(c.vowels.long) { v in
                    HStack(spacing: 12) {
                        ArabicText(text: v.short, size: 30).frame(width: 50)
                        Image(systemName: "arrow.left").foregroundStyle(Palette.ink2)
                        ArabicText(text: v.long, size: 30).frame(width: 60)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(v.tr).font(.subheadline.italic()).foregroundStyle(Palette.accent)
                            RichText(v.rule).font(.caption).foregroundStyle(Palette.ink2)
                        }
                        Spacer(minLength: 0)
                        SpeakButton(text: v.long, size: 34)
                    }
                    Divider().overlay(Palette.line)
                }
                HStack(spacing: 8) { Text("краткий").font(.caption).frame(width: 64, alignment: .leading); Capsule().fill(Palette.green).frame(width: 40, height: 10) }
                HStack(spacing: 8) { Text("долгий").font(.caption).frame(width: 64, alignment: .leading); Capsule().fill(Palette.gold).frame(width: 80, height: 10) }
                Text(c.vowels.maddNote).font(.caption).foregroundStyle(Palette.ink2)
            }
            .glassCard(24, padding: 20)
        case .rule(let id):
            if let r = c.ruleById[id] {
                VStack(alignment: .leading, spacing: 12) {
                    HStack { Text(r.title).font(.title2.weight(.bold)); Spacer(); Text(r.ar).font(Fonts.ar(18)).foregroundStyle(Palette.ink2) }
                    RichText(r.explain).fixedSize(horizontal: false, vertical: true)
                    if id == "sun" || id == "moon" {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
                            ForEach(id == "sun" ? c.readingRules.sunLetters : c.readingRules.moonLetters, id: \.self) { ch in
                                ArabicText(text: ch, size: 26).frame(maxWidth: .infinity, minHeight: 46)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(id == "sun" ? Palette.goldSoft : Palette.mintSoft))
                            }
                        }
                        .environment(\.layoutDirection, .rightToLeft)
                    }
                }
                .glassCard(24, padding: 20)
            }
        case .reading:
            VStack(alignment: .leading, spacing: 12) {
                Text("Читаем").font(.title2.weight(.bold))
                Text("Прочитай вслух, затем проверь себя прослушиванием. Справа налево!").font(.footnote).foregroundStyle(Palette.ink2)
                ForEach(lesson.reading ?? [], id: \.self) { r in
                    HStack(spacing: 12) {
                        SpeakButton(text: r.ar, size: 36)
                        Text(r.ru ?? "").font(.footnote).foregroundStyle(Palette.ink2)
                        Spacer(minLength: 6)
                        ArHint(ar: r.ar, tr: r.tr, size: 30)
                    }
                    Divider().overlay(Palette.line)
                }
                Text("Озвучка — синтез речи iOS: годится для узнавания, но не как эталон произношения.").font(.caption2).foregroundStyle(Palette.ink2)
            }
            .glassCard(24, padding: 20)
        case .zones:
            VStack(alignment: .leading, spacing: 12) {
                Text("Пять областей артикуляции").font(.title2.weight(.bold))
                Text("Нажми на область схемы.").font(.footnote).foregroundStyle(Palette.ink2)
                MakharijMapView(active: $zone)
                if let z = c.makharij.zones.first(where: { $0.id == zone }) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack { Text(z.nameRu).font(.headline); Spacer(); Text(z.nameAr).font(Fonts.ar(18)) }
                        RichText(z.explain).font(.subheadline)
                        ArabicText(text: z.letters.joined(separator: " "), size: 28, align: .trailing).frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .padding(12).background(RoundedRectangle(cornerRadius: 16).fill(Palette.mintSoft))
                }
                Text(c.makharij.note).font(.caption).foregroundStyle(Palette.ink2)
            }
            .glassCard(24, padding: 20)
        case .words(let ids):
            VStack(alignment: .leading, spacing: 12) {
                Text("Новые слова").font(.title2.weight(.bold))
                Text("Прочитай и послушай. Затем — упражнения на 12 из них; остальные попадут в повторение.").font(.footnote).foregroundStyle(Palette.ink2)
                ForEach(ids, id: \.self) { wid in
                    if let w = c.wordById[wid] {
                        HStack(spacing: 10) {
                            SpeakButton(text: w.ar, size: 34)
                            Text(w.ru).font(.subheadline)
                            Spacer(minLength: 6)
                            ArHint(ar: w.ar, tr: w.tr, size: 26)
                        }
                        Divider().overlay(Palette.line)
                    }
                }
            }
            .glassCard(24, padding: 20)
        case .ex:
            EmptyView()
        }
    }
}

struct LetterIntroCard: View {
    let l: Letter
    var body: some View {
        let f = Arabic.forms(l.char, connects: l.connects)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(l.nameRu).font(.title2.weight(.bold))
                Text(l.nameAr).font(Fonts.ar(20)).foregroundStyle(Palette.ink2)
                Spacer()
                Chip(text: "\(l.translit) · [\(l.ipa)]", tone: .mint)
            }
            VStack(spacing: 6) {
                ArabicText(text: l.char, size: 110)
                SpeakButton(text: l.char != "ا" ? "\(l.nameAr)، \(l.char)\u{064E}" : l.nameAr, label: "Слушать")
                Text("≈ \(l.ru)").font(.footnote).foregroundStyle(Palette.ink2)
            }
            .frame(maxWidth: .infinity)
            HStack(spacing: 8) {
                ForEach([("отдельно", f.isolated), ("начало", f.initial), ("середина", f.medial), ("конец", f.final)], id: \.0) { item in
                    VStack(spacing: 4) {
                        ArabicText(text: item.1, size: 36)
                        Text(item.0).font(.caption2).foregroundStyle(Palette.ink2)
                    }
                    .frame(maxWidth: .infinity, minHeight: 84)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Palette.mintSoft.opacity(0.7)))
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            if !l.connects {
                Notice(text: "Эта буква не соединяется со следующей: начальная форма совпадает с отдельной, срединная — с конечной.", tone: .gold)
            }
            (Text("Как произносить. ").bold() + Text(Rich.attributed(l.articulation))).fixedSize(horizontal: false, vertical: true)
            if !l.mistakes.isEmpty && l.mistakes != "—" {
                (Text("Частая ошибка. ").bold() + Text(Rich.attributed(l.mistakes))).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .top) {
                ForEach(l.examples, id: \.self) { e in
                    VStack(spacing: 2) {
                        ArHint(ar: e.ar, tr: e.tr, size: 26)
                        Text(e.ru).font(.caption).foregroundStyle(Palette.ink2)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text("Примеры показывают букву в словах — читать их целиком научимся позже.").font(.caption2).foregroundStyle(Palette.ink2)
        }
        .glassCard(24, padding: 20)
    }
}

struct HamzaCard: View {
    var body: some View {
        let h = Catalog.shared.alphabet.hamza
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(h.nameRu).font(.title2.weight(.bold))
                Text(h.nameAr).font(Fonts.ar(20)).foregroundStyle(Palette.ink2)
                Spacer()
                Chip(text: "\(h.translit) · [\(h.ipa)]", tone: .mint)
            }
            ArabicText(text: h.char, size: 100).frame(maxWidth: .infinity)
            (Text("Как произносить. ").bold() + Text(Rich.attributed(h.articulation))).fixedSize(horizontal: false, vertical: true)
            Text("Где пишется:").font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(h.seats, id: \.self) { s in
                    VStack(spacing: 4) { ArabicText(text: s.ar, size: 30); Text(s.ru).font(.caption2).foregroundStyle(Palette.ink2).multilineTextAlignment(.center) }
                        .frame(maxWidth: .infinity, minHeight: 80).background(RoundedRectangle(cornerRadius: 14).fill(Palette.mintSoft.opacity(0.7)))
                }
            }
            HStack(alignment: .top) {
                ForEach(h.examples, id: \.self) { e in
                    VStack(spacing: 2) { ArHint(ar: e.ar, tr: e.tr, size: 24); Text(e.ru).font(.caption).foregroundStyle(Palette.ink2) }.frame(maxWidth: .infinity)
                }
            }
        }
        .glassCard(24, padding: 20)
    }
}

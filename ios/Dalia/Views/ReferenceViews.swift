import SwiftUI

// Справочник: алфавит, буква (изучение и письмо), правила чтения, махаридж.

struct AlphabetView: View {
    var body: some View {
        let s = Store.shared.state
        let c = Catalog.shared
        let learned = Set(s.learnedLetters.map(\.char))
        Screen(title: "Алфавит") {
            PageIntro(ar: "الْحُرُوف الْعَرَبِيَّة", sub: "28 букв. Нажми на букву: формы, произношение, примеры и письмо. Золотая точка — буква пройдена в уроках.")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                ForEach(c.letters) { l in
                    NavigationLink(value: Route.letter(l.id)) { LetterTile(char: l.char, name: l.nameRu, learned: learned.contains(l.char)) }
                        .buttonStyle(.plain)
                }
                NavigationLink(value: Route.hamza) { LetterTile(char: "ء", name: "Хамза", learned: false) }.buttonStyle(.plain)
            }
            .environment(\.layoutDirection, .rightToLeft)

            SectionTitle(title: "Похожие буквы")
            ForEach(c.alphabet.similarGroups) { g in
                VStack(alignment: .leading, spacing: 6) {
                    ArabicText(text: g.letters.joined(separator: "   "), size: 32, align: .trailing).frame(maxWidth: .infinity, alignment: .trailing)
                    RichText(g.hint).font(.footnote).foregroundStyle(Palette.ink2)
                }
                .glassCard(20)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Шесть несоединяемых букв").font(.headline)
                ArabicText(text: "ا د ذ ر ز و", size: 32, align: .trailing).frame(maxWidth: .infinity, alignment: .trailing)
                RichText("Они соединяются с предыдущей буквой, но не со следующей. Поэтому в слове دَرَسَ после د и ر идёт разрыв — это не пробел между словами.").font(.footnote)
            }
            .glassCard(20)
        }
    }
}

struct LetterTile: View {
    var char: String
    var name: String
    var learned: Bool
    var body: some View {
        VStack(spacing: 2) {
            ArabicText(text: char, size: 36)
            Text(name).font(.caption2).foregroundStyle(Palette.ink2).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, minHeight: 78)
        .overlay(alignment: .topTrailing) {
            if learned { Circle().fill(Palette.gold).frame(width: 8, height: 8).padding(8) }
        }
        .glassCard(18, interactive: true, padding: 0)
    }
}

struct LetterView: View {
    let id: String
    @State private var tab = 0
    var body: some View {
        let c = Catalog.shared
        if let l = c.letterById[id], let idx = c.letters.firstIndex(of: l) {
            let item = Store.shared.state.srs["L:" + l.char]
            Screen(title: l.nameRu, large: false) {
                HStack {
                    Picker("", selection: $tab) { Text("Изучение").tag(0); Text("Письмо").tag(1) }
                        .pickerStyle(.segmented).frame(maxWidth: 240)
                    Spacer()
                    if let item { Chip(text: item.isLearned ? "Выучена" : "В повторении", tone: item.isLearned ? .mint : .plain) }
                }
                if tab == 0 {
                    LetterIntroCard(l: l)
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Видео произношения", systemImage: "video").font(.headline)
                        Text("Здесь появится короткое видео: как ставить губы и язык для «\(l.nameRu)». Видео добавляются по мере того, как их записывает и проверяет преподаватель с иджазой.")
                            .font(.footnote).foregroundStyle(Palette.ink2)
                    }
                    .glassCard(20)
                } else {
                    TracePad(glyph: l.char)
                }
                HStack {
                    if idx > 0 {
                        let p = c.letters[idx - 1]
                        NavigationLink(value: Route.letter(p.id)) { Label("\(p.char) \(p.nameRu)", systemImage: "chevron.left") }
                            .buttonStyle(SecondaryButtonStyle(full: false))
                    }
                    Spacer()
                    if idx + 1 < c.letters.count {
                        let n = c.letters[idx + 1]
                        NavigationLink(value: Route.letter(n.id)) { Text("\(n.nameRu) \(n.char) ›") }
                            .buttonStyle(SecondaryButtonStyle(full: false))
                    } else {
                        NavigationLink(value: Route.hamza) { Text("Хамза ء ›") }.buttonStyle(SecondaryButtonStyle(full: false))
                    }
                }
            }
        } else {
            Screen(title: "Буква") { Notice(text: "Буква не найдена.") }
        }
    }
}

/// Письмо пальцем поверх контура буквы. Проверка — самостоятельная.
struct TracePad: View {
    let glyph: String
    @State private var strokes: [[CGPoint]] = []
    @State private var current: [CGPoint] = []
    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                ArabicText(text: glyph, size: 220, color: Palette.mint.opacity(0.55))
                Canvas { ctx, _ in
                    for s in strokes + [current] where s.count > 1 {
                        var p = Path(); p.addLines(s)
                        ctx.stroke(p, with: .color(Palette.green), style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                    }
                }
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { current.append($0.location) }
                    .onEnded { _ in strokes.append(current); current = [] })
            }
            .frame(height: 320)
            .frame(maxWidth: .infinity)
            .glassCard(24, padding: 0)
            Button { strokes = []; current = [] } label: { Label("Стереть", systemImage: "arrow.counterclockwise") }
                .buttonStyle(SecondaryButtonStyle(full: false))
            Text("Обведи букву по контуру. Пиши справа налево и сверху вниз; точки ставь в конце. Проверка — самостоятельная: сравни с образцом.")
                .font(.footnote).foregroundStyle(Palette.ink2).multilineTextAlignment(.center)
        }
    }
}

struct RulesView: View {
    var body: some View {
        let c = Catalog.shared
        Screen(title: "Правила чтения") {
            PageIntro(ar: "قَوَاعِد الْقِرَاءَة", sub: "Огласовки, долгота, артикль и особые написания — справочник ко всем урокам.")
            SectionTitle(title: "Огласовки")
            ForEach(c.vowels.marks) { m in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(m.nameRu).font(.headline)
                            Text(m.nameAr).font(Fonts.ar(16)).foregroundStyle(Palette.ink2)
                        }
                        Spacer()
                        ArabicText(text: m.example, size: 36)
                        SpeakButton(text: m.example, size: 36)
                    }
                    RichText(m.explain).font(.footnote).foregroundStyle(Palette.ink)
                }
                .glassCard(20)
            }
            SectionTitle(title: "Долгие гласные и дифтонги")
            GlassList {
                ForEach(Array(c.vowels.long.enumerated()), id: \.element.id) { i, v in
                    if i > 0 { ListRowDivider() }
                    soundRow(v.long, v.tr, v.rule)
                }
                ForEach(c.vowels.diphthongs) { v in
                    ListRowDivider()
                    soundRow(v.ar, v.tr, v.rule)
                }
            }
            Text(c.vowels.maddNote).font(.caption).foregroundStyle(Palette.ink2)
            SectionTitle(title: "Правила письма")
            ForEach(c.readingRules.rules) { r in
                VStack(alignment: .leading, spacing: 6) {
                    HStack { Text(r.title).font(.headline); Spacer(); Text(r.ar).font(Fonts.ar(18)).foregroundStyle(Palette.ink2) }
                    RichText(r.explain).font(.footnote)
                }
                .glassCard(20)
            }
            SectionTitle(title: "Артикль: примеры")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(c.readingRules.articleExamples, id: \.self) { e in
                    VStack(spacing: 6) {
                        ArHint(ar: e.ar, tr: e.tr, size: 28)
                        Text(e.ru).font(.caption).foregroundStyle(Palette.ink2)
                        Chip(text: e.type == "sun" ? "солнечная" : "лунная", tone: e.type == "sun" ? .gold : .mint)
                    }
                    .frame(maxWidth: .infinity)
                    .glassCard(18, padding: 12)
                }
            }
        }
    }
    private func soundRow(_ ar: String, _ tr: String, _ rule: String) -> some View {
        HStack(spacing: 12) {
            ArabicText(text: ar, size: 30).frame(width: 64)
            VStack(alignment: .leading, spacing: 2) {
                Text(tr).font(.subheadline.italic()).foregroundStyle(Palette.accent)
                RichText(rule).font(.caption).foregroundStyle(Palette.ink2)
            }
            Spacer(minLength: 0)
            SpeakButton(text: ar, size: 34)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }
}

struct MakharijView: View {
    @State private var zone = "throat"
    var body: some View {
        let c = Catalog.shared
        Screen(title: "Махаридж") {
            PageIntro(ar: "مَخَارِج الْحُرُوف", sub: "Места образования звуков. Нажми на область схемы, затем на букву.")
            MakharijMapView(active: $zone).glassCard(24)
            if let z = c.makharij.zones.first(where: { $0.id == zone }) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack { Text(z.nameRu).font(.title3.weight(.bold)); Spacer(); Text(z.nameAr).font(Fonts.ar(20)).foregroundStyle(Palette.ink2) }
                    RichText(z.explain).font(.subheadline)
                    ForEach(Array((z.sub ?? [Zone.Sub(ru: "", letters: z.letters)]).enumerated()), id: \.offset) { _, g in
                        if !g.ru.isEmpty { Text(g.ru).font(.caption).foregroundStyle(Palette.ink2) }
                        HStack(spacing: 8) {
                            ForEach(g.letters, id: \.self) { ch in
                                if let l = c.letterByChar[ch] {
                                    NavigationLink(value: Route.letter(l.id)) {
                                        ArabicText(text: ch, size: 30).frame(width: 52, height: 52).glassCard(14, interactive: true, padding: 0)
                                    }.buttonStyle(.plain)
                                } else {
                                    ArabicText(text: ch, size: 30).frame(width: 52, height: 52).glassCard(14, padding: 0)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .environment(\.layoutDirection, .rightToLeft)
                    }
                }
                .glassCard(22)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Особое внимание").font(.headline)
                ArabicText(text: "ث ح خ ذ ص ض ط ظ ع غ ق", size: 28, align: .trailing).frame(maxWidth: .infinity, alignment: .trailing)
                Text("Этих звуков нет в русском языке, и русскоязычные ученики чаще всего ошибаются именно в них. Открой каждую букву: в карточке есть описание артикуляции и типичная ошибка.").font(.footnote)
                Notice(text: c.makharij.note + " Синтез речи не годится как эталон артикуляции — постановку сложных звуков лучше проверить у преподавателя.", tone: .gold)
            }
            .glassCard(22)
        }
    }
}

/// Условная схема речевого аппарата (вид сбоку): пять областей, нажатие выбирает область.
struct MakharijMapView: View {
    @Binding var active: String
    static let shapes: [(id: String, d: String, color: Color, outline: Bool)] = [
        ("jawf", "M50 92 Q150 82 232 92 L282 92 L282 250 L230 250 L230 176 L50 176 Z", Palette.goldInk, true),
        ("nasal", "M70 52 Q150 34 236 56 L236 84 Q150 70 70 84 Z", Palette.mint, false),
        ("lips", "M22 100 Q40 92 48 104 L48 112 Q34 108 22 114 Z M22 140 Q34 134 48 138 L48 146 Q40 156 22 150 Z", Palette.gold, false),
        ("tongue", "M52 140 Q90 104 160 108 Q210 112 226 150 L226 170 L52 170 Z", Color(hex: 0x7FB59A), false),
        ("throat", "M236 96 L276 96 L276 246 L236 246 Z", Palette.green, false),
    ]
    var body: some View {
        GeometryReader { g in
            let sc = min(g.size.width / 300, g.size.height / 270)
            let t = CGAffineTransform(scaleX: sc, y: sc)
            ZStack(alignment: .topLeading) {
                SVGPath.parse("M60 40 Q20 60 20 100 L20 150 Q20 190 50 200 L70 204 Q60 230 80 262 M60 40 Q150 10 250 40 Q290 60 290 120 L290 262").applying(t)
                    .stroke(Palette.line, lineWidth: 3)
                ForEach(Self.shapes, id: \.id) { s in
                    let p = SVGPath.parse(s.d).applying(t)
                    Group {
                        if s.outline { p.stroke(s.color, style: StrokeStyle(lineWidth: 2.5, dash: [6, 5])) }
                        else { p.fill(s.color) }
                    }
                    .opacity(active == s.id ? 1 : 0.45)
                    .contentShape(p)
                    .onTapGesture { Haptic.tap(); withAnimation { active = s.id } }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel(Catalog.shared.makharij.zones.first { $0.id == s.id }?.nameRu ?? s.id)
                }
                Text("нос").font(.caption2).foregroundStyle(Palette.ink2).position(x: 150 * sc, y: 62 * sc)
                Text("язык").font(.caption2).foregroundStyle(Palette.ink).position(x: 140 * sc, y: 155 * sc)
                Text("горло").font(.caption2).foregroundStyle(.white).rotationEffect(.degrees(-90)).position(x: 256 * sc, y: 172 * sc)
                Text("губы").font(.caption2).foregroundStyle(Palette.ink2).rotationEffect(.degrees(-90)).position(x: 10 * sc, y: 128 * sc)
            }
        }
        .aspectRatio(300 / 270, contentMode: .fit)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
    }
}

/// Мини-разбор путей SVG (M, L, Q, Z) для схемы.
enum SVGPath {
    static func parse(_ d: String) -> Path {
        var p = Path()
        let spaced = d.replacingOccurrences(of: "([MLQZ])", with: " $1 ", options: .regularExpression).replacingOccurrences(of: ",", with: " ")
        let tokens = spaced.split(separator: " ").map(String.init)
        var i = 0
        var cmd = ""
        func num() -> CGFloat {
            guard i < tokens.count else { return 0 }
            defer { i += 1 }
            return CGFloat(Double(tokens[i]) ?? 0)
        }
        while i < tokens.count {
            let t = tokens[i]
            if ["M", "L", "Q", "Z"].contains(t) {
                cmd = t; i += 1
                if cmd == "Z" { p.closeSubpath() }
                continue
            }
            switch cmd {
            case "M": p.move(to: CGPoint(x: num(), y: num())); cmd = "L"
            case "L": p.addLine(to: CGPoint(x: num(), y: num()))
            case "Q": let c = CGPoint(x: num(), y: num()); p.addQuadCurve(to: CGPoint(x: num(), y: num()), control: c)
            default: i += 1
            }
        }
        return p
    }
}

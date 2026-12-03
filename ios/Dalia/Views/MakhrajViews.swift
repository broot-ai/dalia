import SwiftUI

// Махрадж — места выхода звуков. Профиль головы в разрезе: нажмите на подпись или на зону.

/// Зоны схемы: цвет, подпись и положение подписи (в координатах рисунка 360×320).
struct MakhrajZoneStyle {
    let id: String
    let label: String
    let color: Color
    let pill: CGPoint
    let anchor: CGPoint?

    static let all: [MakhrajZoneStyle] = [
        .init(id: "jawf", label: "Полость рта", color: Color(hex: 0x8FC89C), pill: CGPoint(x: 182, y: 84), anchor: CGPoint(x: 196, y: 172)),
        .init(id: "nasal", label: "Нос", color: Color(hex: 0x8EC3B9), pill: CGPoint(x: 300, y: 96), anchor: CGPoint(x: 286, y: 134)),
        .init(id: "lips", label: "Губы", color: Color(hex: 0xF0B07A), pill: CGPoint(x: 34, y: 206), anchor: CGPoint(x: 72, y: 204)),
        .init(id: "tongue", label: "Язык", color: Color(hex: 0xA1BFE2), pill: CGPoint(x: 184, y: 224), anchor: nil),
        .init(id: "throat", label: "Горло", color: Color(hex: 0xC6A6D8), pill: CGPoint(x: 296, y: 262), anchor: nil),
    ]
    static func of(_ id: String) -> MakhrajZoneStyle { all.first { $0.id == id } ?? all[0] }
}

/// Рисунок: профиль головы в разрезе (лицо слева), пять зон махраджа.
struct MakharijIllustration: View {
    @Binding var active: String

    // Контуры (виды координат как в SVG, начало по x = 40)
    private static let head = "M178 0 Q150 40 148 78 Q147 92 140 100 Q138 106 140 112 Q128 140 106 160 Q100 168 108 172 Q118 176 126 176 Q124 184 120 190 Q112 194 112 200 Q116 206 124 206 Q114 210 114 216 Q118 224 128 226 Q124 236 126 248 Q132 268 158 272 Q200 274 232 262 L246 320 L400 320 L400 0 Z"
    private static let hair = "M190 0 Q270 -4 350 14 Q392 34 400 80 L400 0 Z"
    private static let inner = "M132 120 Q230 106 330 118 Q362 128 368 170 L378 320 L300 320 Q290 296 286 270 Q240 268 196 266 Q152 262 138 240 Q128 220 130 190 Z"
    private static let zones: [String: [String]] = [
        "nasal": ["M136 132 Q220 118 320 128 Q342 134 340 150 Q260 142 210 144 Q170 146 140 152 Z"],
        "jawf": ["M134 196 Q170 168 240 164 Q306 164 334 190 L328 204 Q296 182 240 182 Q180 184 138 208 Z"],
        "tongue": ["M136 214 Q150 196 196 192 Q262 188 300 210 Q316 224 310 244 Q284 258 240 256 Q180 252 146 236 Q132 226 136 214 Z"],
        "throat": ["M306 196 Q322 188 340 196 Q352 260 360 320 L316 320 Q314 266 306 196 Z"],
        "lips": ["M110 199 Q113 192 122 191 Q128 196 129 205 Q118 206 110 200 Z", "M112 214 Q114 208 129 208 Q131 216 127 224 Q117 222 112 214 Z"],
    ]
    private static let order = ["nasal", "jawf", "tongue", "throat", "lips"]

    var body: some View {
        GeometryReader { g in
            let sc = g.size.width / 360
            let t = CGAffineTransform(translationX: -40, y: 0).concatenating(CGAffineTransform(scaleX: sc, y: sc))
            let path = { (d: String) in SVGPath.parse(d).applying(t) }
            ZStack(alignment: .topLeading) {
                // Голова
                path(Self.head).fill(LinearGradient(colors: [Color(hex: 0xF4DCCB), Color(hex: 0xE2B9A0)], startPoint: .topLeading, endPoint: .bottomTrailing))
                path(Self.hair).fill(LinearGradient(colors: [Color(hex: 0x5E4E44), Color(hex: 0x857165)], startPoint: .topLeading, endPoint: .bottomTrailing))
                Ellipse().fill(Color(hex: 0xDDAE95)).frame(width: 32 * sc, height: 52 * sc).position(x: 316 * sc, y: 124 * sc)
                Ellipse().fill(Color(hex: 0xD29F86)).frame(width: 16 * sc, height: 30 * sc).position(x: 316 * sc, y: 124 * sc)
                // Разрез
                path(Self.inner).fill(LinearGradient(colors: [Color(hex: 0xF8E4DB), Color(hex: 0xEDC8BA)], startPoint: .leading, endPoint: .trailing))
                ForEach(0..<5, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 8 * sc).fill(Color(hex: 0xF1DDD3))
                        .frame(width: 24 * sc, height: 26 * sc)
                        .position(x: 344 * sc, y: (163 + CGFloat(i) * 32) * sc)
                }
                // Зоны
                ForEach(Self.order, id: \.self) { id in
                    let st = MakhrajZoneStyle.of(id)
                    let on = active == id
                    ForEach(Array((Self.zones[id] ?? []).enumerated()), id: \.offset) { _, d in
                        let p = path(d)
                        p.fill(st.color)
                            .overlay(p.stroke(.white.opacity(on ? 1 : 0.7), lineWidth: on ? 2.5 : 1.2))
                            .shadow(color: on ? st.color.opacity(0.9) : .clear, radius: on ? 10 : 0)
                            .opacity(on ? 1 : 0.5)
                            .contentShape(p)
                            .onTapGesture { pick(id) }
                    }
                }
                // Зубы
                RoundedRectangle(cornerRadius: 2 * sc).fill(Color(hex: 0xFFFDF8)).frame(width: 7 * sc, height: 8 * sc).position(x: 91.5 * sc, y: 200 * sc)
                RoundedRectangle(cornerRadius: 2 * sc).fill(Color(hex: 0xFFFDF8)).frame(width: 7 * sc, height: 8 * sc).position(x: 91.5 * sc, y: 212 * sc)
                // Выноски и подписи
                ForEach(MakhrajZoneStyle.all, id: \.id) { st in
                    if let a = st.anchor {
                        Path { p in
                            p.move(to: CGPoint(x: st.pill.x * sc, y: st.pill.y * sc))
                            p.addLine(to: CGPoint(x: a.x * sc, y: a.y * sc))
                        }
                        .stroke(Color.white.opacity(0.95), style: StrokeStyle(lineWidth: 1.4, dash: active == st.id ? [] : [3, 3]))
                        Circle().fill(st.color).overlay(Circle().stroke(.white, lineWidth: 2))
                            .frame(width: 10, height: 10).position(x: a.x * sc, y: a.y * sc)
                    }
                }
                ForEach(MakhrajZoneStyle.all, id: \.id) { st in
                    let on = active == st.id
                    Button { pick(st.id) } label: {
                        Text(st.label)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color(hex: 0x1B332B))
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(Capsule().fill(on ? st.color : Color.white.opacity(0.92)))
                            .overlay(Capsule().strokeBorder(on ? .white : st.color, lineWidth: on ? 2 : 1.5))
                            .shadow(color: .black.opacity(on ? 0.18 : 0.08), radius: on ? 6 : 3, y: 2)
                            .scaleEffect(on ? 1.06 : 1)
                    }
                    .buttonStyle(.plain)
                    .position(x: st.pill.x * sc, y: st.pill.y * sc)
                    .accessibilityLabel(Catalog.shared.makharij.zones.first { $0.id == st.id }?.nameRu ?? st.label)
                    .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: active)
        }
        .aspectRatio(360 / 320, contentMode: .fit)
        .background(LinearGradient(colors: [Color(hex: 0xFDFBF6), Color(hex: 0xF4F1E8)], startPoint: .top, endPoint: .bottom))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .environment(\.layoutDirection, .leftToRight)
    }

    private func pick(_ id: String) {
        Haptic.tap()
        active = id
    }
}

struct MakharijView: View {
    @State private var zone = "throat"
    @State private var showDetail = false

    var body: some View {
        let c = Catalog.shared
        Screen(title: "Махрадж") {
            PageIntro(ar: "مَخَارِج الْحُرُوف", sub: "Места выхода звуков — точки, где образуется каждая буква. Нажмите на подпись или на зону.")
            MakharijIllustration(active: $zone)
                .shadow(color: Palette.green.opacity(0.10), radius: 16, y: 8)
            if let z = c.makharij.zones.first(where: { $0.id == zone }) {
                let st = MakhrajZoneStyle.of(z.id)
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Circle().fill(st.color).frame(width: 12, height: 12)
                        Text(z.nameRu).font(.title2.weight(.bold)).foregroundStyle(Palette.ink)
                        Spacer()
                        Text(z.nameAr).font(Fonts.ar(24)).foregroundStyle(Palette.accent)
                    }
                    RichText(z.explain).font(.body).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
                    Button { showDetail = true } label: {
                        HStack(spacing: 4) { Text("Подробнее"); Image(systemName: "arrow.right") }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.accent)
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(24, padding: 18)
                .id(z.id)
                .transition(.opacity)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Особое внимание").font(.headline)
                ArabicText(text: "ث ح خ ذ ص ض ط ظ ع غ ق", size: 28, align: .trailing).frame(maxWidth: .infinity, alignment: .trailing)
                Text("Этих звуков нет в русском языке, и русскоязычные ученики чаще всего ошибаются именно в них. Откройте каждую букву: в карточке есть описание артикуляции и типичная ошибка.").font(.footnote)
                Notice(text: c.makharij.note + " Синтез речи не годится как эталон артикуляции — постановку сложных звуков лучше проверить у преподавателя.", tone: .gold)
            }
            .glassCard(22)
        }
        .sheet(isPresented: $showDetail) {
            MakhrajDetailSheet(zoneId: zone).presentationDetents([.medium, .large])
        }
    }
}

/// «Подробнее»: буквы зоны по уровням — нажатие открывает букву, кнопка озвучивает.
struct MakhrajDetailSheet: View {
    let zoneId: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let c = Catalog.shared
        NavigationStack {
            ScrollView {
                if let z = c.makharij.zones.first(where: { $0.id == zoneId }) {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Circle().fill(MakhrajZoneStyle.of(z.id).color).frame(width: 14, height: 14)
                            Text(z.nameRu).font(.title2.weight(.bold))
                            Spacer()
                            Text(z.nameAr).font(Fonts.ar(26)).foregroundStyle(Palette.accent)
                        }
                        RichText(z.explain).fixedSize(horizontal: false, vertical: true)
                        ForEach(Array((z.sub ?? [Zone.Sub(ru: "Буквы", letters: z.letters)]).enumerated()), id: \.offset) { _, g in
                            Text(g.ru).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink2)
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                                ForEach(g.letters, id: \.self) { ch in letterCell(ch) }
                            }
                            .environment(\.layoutDirection, .rightToLeft)
                        }
                        Text(c.makharij.note).font(.caption).foregroundStyle(Palette.ink2)
                    }
                    .padding(20)
                }
            }
            .background(AppBackground())
            .navigationTitle("Махрадж")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
        }
    }

    @ViewBuilder private func letterCell(_ ch: String) -> some View {
        let l = Catalog.shared.letterByChar[ch]
        VStack(spacing: 6) {
            ArabicText(text: ch, size: 38)
            Text(l?.nameRu ?? (ch == "ء" ? "Хамза" : "")).font(.caption).foregroundStyle(Palette.ink2).lineLimit(1)
            HStack(spacing: 6) {
                SpeakButton(text: l.map { "\($0.nameAr)، \(ch)\u{064E}" } ?? ch, size: 32)
                if let l {
                    NavigationLink(value: Route.letter(l.id)) {
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Palette.accent)
                            .frame(width: 32, height: 32).glassCapsule(interactive: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Открыть букву \(l.nameRu)")
                }
            }
        }
        .frame(maxWidth: .infinity)
        .glassCard(18, padding: 10)
    }
}

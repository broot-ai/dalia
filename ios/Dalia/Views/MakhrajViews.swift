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

/// Подписи на картинках из макета (доли ширины и высоты картинки) → зона махраджа.
struct MakhrajHotspot { let zone: String; let x: CGFloat; let y: CGFloat; let w: CGFloat; var h: CGFloat? = nil }

enum MakhrajPhoto: Int, CaseIterable {
    case side, front
    var title: String { self == .side ? "Профиль (сбоку)" : "Анфас (спереди)" }
    var asset: String { self == .side ? "MakhrajSide" : "MakhrajFront" }
    var ratio: CGFloat { self == .side ? 500 / 430 : 476 / 446 }
    var spots: [MakhrajHotspot] {
        switch self {
        case .side: return [
            .init(zone: "jawf", x: 0.485, y: 0.149, w: 0.165, h: 0.100), .init(zone: "nasal", x: 0.865, y: 0.212, w: 0.145, h: 0.100),
            .init(zone: "lips", x: 0.101, y: 0.499, w: 0.162, h: 0.100), .init(zone: "tongue", x: 0.435, y: 0.594, w: 0.172, h: 0.100),
            .init(zone: "throat", x: 0.886, y: 0.671, w: 0.178, h: 0.100),
        ]
        case .front: return [
            .init(zone: "nasal", x: 0.504, y: 0.169, w: 0.158, h: 0.072), .init(zone: "tongue", x: 0.505, y: 0.489, w: 0.173, h: 0.074),
            .init(zone: "lips", x: 0.103, y: 0.506, w: 0.066, h: 0.174), .init(zone: "throat", x: 0.880, y: 0.610, w: 0.115, h: 0.452),
        ]
        }
    }
}

/// Картинка из макета с нажимаемыми подписями: выбранная зона обводится и «дышит».
struct MakhrajPhotoView: View {
    let photo: MakhrajPhoto
    @Binding var active: String
    @State private var pulse = false
    var body: some View {
        Image(photo.asset).resizable().aspectRatio(photo.ratio, contentMode: .fit)
            .overlay {
                GeometryReader { g in
                    ForEach(photo.spots, id: \.zone) { sp in
                        let on = active == sp.zone
                        let w = sp.w * g.size.width + 8
                        let h = (sp.h ?? 0.1) * g.size.height + 8
                        Button { Haptic.tap(); withAnimation(.spring(response: 0.35)) { active = sp.zone } } label: {
                            Capsule()
                                .strokeBorder(on ? MakhrajZoneStyle.of(sp.zone).color : .clear, lineWidth: 3)
                                .shadow(color: on ? MakhrajZoneStyle.of(sp.zone).color.opacity(0.8) : .clear, radius: pulse ? 10 : 3)
                                .frame(width: w, height: h)
                                .frame(width: max(w, 48), height: max(h, 48))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .position(x: sp.x * g.size.width, y: sp.y * g.size.height)
                        .accessibilityLabel(Catalog.shared.makharij.zones.first { $0.id == sp.zone }?.nameRu ?? sp.zone)
                        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(.white.opacity(0.6), lineWidth: 1))
            .shadow(color: Palette.green.opacity(0.12), radius: 16, y: 8)
            .onAppear { withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true } }
    }
}

/// Карточка выбранной зоны с «Подробнее».
struct MakhrajZoneCard: View {
    let zoneId: String
    var onMore: () -> Void
    var body: some View {
        if let z = Catalog.shared.makharij.zones.first(where: { $0.id == zoneId }) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(z.nameRu).font(.title2.weight(.bold)).foregroundStyle(Palette.ink)
                    Spacer()
                    Text(z.nameAr).font(Fonts.ar(24)).foregroundStyle(Palette.accent)
                }
                RichText(z.explain).font(.body).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
                Button(action: onMore) {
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
    }
}

struct MakhrajKind {
    let n: Int, title: String, sub: String
    static let all: [MakhrajKind] = [
        .init(n: 1, title: "Классический", sub: "Горло, язык, губы и другие основные точки."),
        .init(n: 2, title: "Вертикальный список", sub: "Глубокая часть, середина и ближняя часть."),
        .init(n: 3, title: "Минималистичный", sub: "Упрощённый вариант для быстрого изучения."),
        .init(n: 4, title: "Расширенный", sub: "Подробная схема с дополнительными точками."),
        .init(n: 5, title: "Карусель (слайдер)", sub: "Интерактивный вид с переключением зон."),
    ]
}

struct MakharijView: View {
    @State private var zone = "throat"
    @AppStorage("makhrajPhoto") private var photoRaw = "side"
    @State private var showDetail = false
    private var photo: Binding<MakhrajPhoto> {
        Binding(get: { photoRaw == "front" ? .front : .side }, set: { photoRaw = $0 == .front ? "front" : "side" })
    }

    var body: some View {
        let c = Catalog.shared
        Screen(title: "Махрадж") {
            PageIntro(ar: "مَخَارِج الْحُرُوف", sub: "Места выхода звуков, или точки на области схождения звуков на букву.")
            Picker("Вид схемы", selection: photo) {
                ForEach(MakhrajPhoto.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            MakhrajPhotoView(photo: photo.wrappedValue, active: $zone).id(photoRaw)
            Text("Нажмите на подпись на схеме").font(.caption).foregroundStyle(Palette.ink2).frame(maxWidth: .infinity)
            MakhrajZoneCard(zoneId: zone) { showDetail = true }

            SectionTitle(title: "Виды махраджа")
            VStack(spacing: 12) {
                ForEach(MakhrajKind.all, id: \.n) { k in
                    NavigationLink(value: Route.makhrajView(k.n)) {
                        HStack(spacing: 14) {
                            Image("MakhrajThumb\(k.n)").resizable().scaledToFill()
                                .frame(width: 92, height: 96).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Вид \(k.n). \(k.title)").font(.headline).foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
                                Text(k.sub).font(.subheadline).foregroundStyle(Palette.ink2).multilineTextAlignment(.leading)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                                .frame(width: 40, height: 40).glassCapsule(interactive: true)
                        }
                        .glassCard(24, interactive: true, padding: 10)
                    }
                    .buttonStyle(.plain)
                }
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

// MARK: - Пять видов

struct MakhrajVariantView: View {
    let kind: Int
    @State private var zone = "throat"
    @State private var open: Set<String> = ["throat"]
    @State private var page = "throat"
    @State private var showDetail = false
    private let order = ["jawf", "throat", "tongue", "lips", "nasal"]

    var body: some View {
        let c = Catalog.shared
        let k = MakhrajKind.all.first { $0.n == kind } ?? MakhrajKind.all[0]
        let zones = order.compactMap { id in c.makharij.zones.first { $0.id == id } }
        Screen(title: k.title, large: false) {
            Text(k.sub).font(.subheadline).foregroundStyle(Palette.ink2)
            switch kind {
            case 1:
                MakharijIllustration(active: $zone)
                MakhrajZoneCard(zoneId: zone) { showDetail = true }
            case 2:
                VStack(spacing: 0) {
                    ForEach(Array(zones.enumerated()), id: \.element.id) { i, z in
                        if i > 0 { ListRowDivider() }
                        DisclosureGroup(isExpanded: Binding(get: { open.contains(z.id) }, set: { v in withAnimation { if v { open.insert(z.id) } else { open.remove(z.id) } } })) {
                            VStack(alignment: .leading, spacing: 10) {
                                RichText(z.explain).font(.footnote).foregroundStyle(Palette.ink2)
                                ForEach(Array((z.sub ?? [Zone.Sub(ru: "Буквы", letters: z.letters)]).enumerated()), id: \.offset) { _, g in
                                    HStack(alignment: .center) {
                                        Text(g.ru).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink2)
                                        Spacer()
                                        letterRow(g.letters, size: 26)
                                    }
                                }
                            }
                            .padding(.top, 8)
                        } label: {
                            zoneLabel(z)
                        }
                        .tint(Palette.accent)
                        .padding(.horizontal, 14).padding(.vertical, 12)
                    }
                }
                .glassCard(22, padding: 0)
            case 3:
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(zones) { z in
                        VStack(alignment: .leading, spacing: 8) {
                            zoneLabel(z)
                            ArabicText(text: z.letters.joined(separator: " "), size: 24, align: .trailing)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
                        .glassCard(20, padding: 14)
                    }
                }
            case 4:
                MakhrajPhotoView(photo: .side, active: $zone)
                ForEach(zones) { z in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack { zoneLabel(z); Spacer(); Text(z.nameAr).font(Fonts.ar(20)).foregroundStyle(Palette.accent) }
                        RichText(z.explain).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        ForEach(Array((z.sub ?? [Zone.Sub(ru: "Буквы", letters: z.letters)]).enumerated()), id: \.offset) { _, g in
                            Text(g.ru).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink2)
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                                ForEach(g.letters, id: \.self) { ch in
                                    VStack(spacing: 4) {
                                        ArabicText(text: ch, size: 28)
                                        SpeakButton(text: c.letterByChar[ch].map { "\($0.nameAr)، \(ch)\u{064E}" } ?? ch, size: 30)
                                    }
                                    .frame(maxWidth: .infinity).padding(.vertical, 6)
                                    .background(RoundedRectangle(cornerRadius: 14).fill(MakhrajZoneStyle.of(z.id).color.opacity(0.18)))
                                }
                            }
                            .environment(\.layoutDirection, .rightToLeft)
                        }
                    }
                    .glassCard(22, tint: zone == z.id ? MakhrajZoneStyle.of(z.id).color.opacity(0.25) : nil)
                    .onTapGesture { withAnimation { zone = z.id } }
                }
            default:
                TabView(selection: $page) {
                    ForEach(zones) { z in
                        VStack(alignment: .leading, spacing: 12) {
                            MakhrajPhotoView(photo: .side, active: .constant(z.id)).allowsHitTesting(false)
                            HStack { zoneLabel(z); Spacer(); Text(z.nameAr).font(Fonts.ar(22)).foregroundStyle(Palette.accent) }
                            RichText(z.explain).font(.subheadline).lineLimit(4)
                            letterRow(z.letters, size: 26).frame(maxWidth: .infinity, alignment: .trailing)
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .glassCard(26, padding: 0)
                        .padding(.horizontal, 2)
                        .tag(z.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: 560)
                HStack(spacing: 14) {
                    GlassIconButton(icon: "chevron.left", size: 44) { step(-1) }
                    Spacer()
                    HStack(spacing: 8) {
                        ForEach(order, id: \.self) { id in
                            Circle().fill(id == page ? Palette.green : Palette.mint).frame(width: 8, height: 8)
                        }
                    }
                    Spacer()
                    GlassIconButton(icon: "chevron.right", size: 44) { step(1) }
                }
            }
        }
        .sheet(isPresented: $showDetail) { MakhrajDetailSheet(zoneId: zone).presentationDetents([.medium, .large]) }
    }

    private func step(_ d: Int) {
        guard let i = order.firstIndex(of: page) else { return }
        withAnimation { page = order[(i + d + order.count) % order.count] }
    }
    private func zoneLabel(_ z: Zone) -> some View {
        HStack(spacing: 8) {
            Circle().fill(MakhrajZoneStyle.of(z.id).color).frame(width: 12, height: 12)
            Text(z.nameRu).font(.headline).foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
        }
    }
    private func letterRow(_ letters: [String], size: CGFloat) -> some View {
        HStack(spacing: 6) {
            ForEach(letters, id: \.self) { ch in
                if let l = Catalog.shared.letterByChar[ch] {
                    NavigationLink(value: Route.letter(l.id)) { ArabicText(text: ch, size: size).frame(minWidth: 30) }.buttonStyle(.plain)
                } else {
                    ArabicText(text: ch, size: size).frame(minWidth: 30)
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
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

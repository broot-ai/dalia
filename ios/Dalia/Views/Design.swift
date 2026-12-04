import SwiftUI
import UIKit

// Дизайн-система Dália для iOS.
// Жидкое стекло (iOS 26) — для панелей, кнопок, плашек и плеера; на iOS 17–18 — системный материал.
// Цвета — только палитра бренда (Palette): зелёный — акцент, мятный — вторичное, золото — важное.

// MARK: - Шрифты

enum Fonts {
    private static func has(_ name: String) -> Bool { UIFont(name: name, size: 12) != nil }
    static let amiri = has("Amiri-Regular")
    static let amiriBold = has("Amiri-Bold")
    static let amiriQuran = has("AmiriQuran-Regular")

    /// Арабский учебный текст (Amiri, как на сайте).
    static func ar(_ size: CGFloat, bold: Bool = false) -> Font {
        let s = size * CGFloat(Store.shared.state.settings.arScale)
        if bold && amiriBold { return .custom("Amiri-Bold", fixedSize: s) }
        return amiri ? .custom("Amiri-Regular", fixedSize: s) : .system(size: s, weight: bold ? .semibold : .regular)
    }
    /// Текст Корана (Amiri Quran — шрифт для рисования мусхафа).
    static func quran(_ size: CGFloat) -> Font {
        let s = size * CGFloat(Store.shared.state.settings.arScale)
        if amiriQuran { return .custom("AmiriQuran-Regular", fixedSize: s) }
        return ar(size)
    }
    static func brand(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .serif) }
}

// MARK: - Фон

struct AppBackground: View {
    var body: some View {
        ZStack {
            Palette.background
            // Мягкие пятна палитры под стеклом: мятное сверху, золотое снизу
            Circle().fill(Palette.mint.opacity(0.35)).frame(width: 420).blur(radius: 90).offset(x: -140, y: -320)
            Circle().fill(Palette.gold.opacity(0.18)).frame(width: 360).blur(radius: 100).offset(x: 170, y: 380)
            Circle().fill(Palette.green.opacity(0.08)).frame(width: 300).blur(radius: 80).offset(x: 160, y: -60)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Стекло

extension View {
    /// Карточка из жидкого стекла (или материала на старых iOS).
    @ViewBuilder
    func glassCard(_ radius: CGFloat = 22, tint: Color? = nil, interactive: Bool = false, padding: CGFloat? = 16) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let content = self.padding(padding ?? 0)
        if #available(iOS 26.0, *) {
            // contentShape: нажатие засчитывается по всей стеклянной карточке, а не только по тексту и иконкам
            content.contentShape(shape).glassEffect(glass(tint, interactive), in: shape)
        } else {
            content
                .background(shape.fill(.regularMaterial))
                .background(shape.fill((tint ?? Palette.surface).opacity(tint == nil ? 0.55 : 0.35)))
                .overlay(shape.strokeBorder(Palette.line.opacity(0.7), lineWidth: 0.5))
                .shadow(color: Palette.green.opacity(0.06), radius: 12, y: 6)
                .contentShape(shape)
        }
    }

    /// Капсула из стекла — для плашек и маленьких кнопок.
    @ViewBuilder
    func glassCapsule(tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            self.contentShape(Capsule()).glassEffect(glass(tint, interactive), in: Capsule())
        } else {
            self.background(Capsule().fill(.thinMaterial)).background(Capsule().fill((tint ?? Palette.surface).opacity(0.4)))
                .overlay(Capsule().strokeBorder(Palette.line.opacity(0.7), lineWidth: 0.5))
                .contentShape(Capsule())
        }
    }
}

@available(iOS 26.0, *)
private func glass(_ tint: Color?, _ interactive: Bool) -> Glass {
    var g = Glass.regular
    if let tint { g = g.tint(tint) }
    // .interactive() отключено: на iOS 26 оно перехватывает нажатия у ссылок и кнопок
    _ = interactive
    return g
}

/// Группа стеклянных элементов (на iOS 26 они «сливаются» при сближении).
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content
    var body: some View {
        if #available(iOS 26.0, *) { GlassEffectContainer(spacing: spacing) { content } }
        else { content }
    }
}

// MARK: - Кнопки

/// Главная кнопка: зелёное стекло, белый текст.
struct PrimaryButtonStyle: ButtonStyle {
    var full = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.vertical, 15).padding(.horizontal, 22)
            .frame(maxWidth: full ? .infinity : nil)
            .background {
                Capsule().fill(LinearGradient(colors: [Palette.green, Palette.theme.primary.mix(.black, 0.18).color], startPoint: .top, endPoint: .bottom))
            }
            .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 1))
            .modifier(GlassSheen())
            .shadow(color: Palette.green.opacity(0.28), radius: configuration.isPressed ? 4 : 10, y: configuration.isPressed ? 2 : 6)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
private struct GlassSheen: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(Palette.green.opacity(0.85)).interactive(), in: Capsule())
        } else { content }
    }
}

/// Вторичная кнопка: прозрачное стекло, зелёный текст.
struct SecondaryButtonStyle: ButtonStyle {
    var full = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Palette.accent)
            .padding(.vertical, 14).padding(.horizontal, 20)
            .frame(maxWidth: full ? .infinity : nil)
            .glassCapsule(tint: Palette.mint.opacity(0.25), interactive: true)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Круглая стеклянная кнопка-иконка.
struct GlassIconButton: View {
    var icon: String
    var size: CGFloat = 40
    var tint: Color = Palette.accent
    var active = false
    var action: () -> Void
    var body: some View {
        Button(action: { Haptic.tap(); action() }) {
            Image(systemName: icon)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(active ? .white : tint)
                .frame(width: size, height: size)
                .background { if active { Circle().fill(Palette.green) } }
                .glassCapsule(tint: active ? Palette.green : nil, interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Self.labels[icon] ?? icon)
    }
    static let labels: [String: String] = [
        "xmark": "Закрыть", "chevron.left": "Назад", "chevron.right": "Дальше", "stop.fill": "Остановить",
        "backward.end.fill": "Предыдущий аят", "forward.end.fill": "Следующий аят", "slider.horizontal.3": "Настройки чтеца",
    ]
}

// MARK: - Мелкие элементы

enum ChipTone { case plain, mint, gold, green, wrong }

struct Chip: View {
    var text: String
    var icon: String? = nil
    var tone: ChipTone = .plain
    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon).font(.caption2.weight(.bold)) }
            Text(text).font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .foregroundStyle(fg)
        .background(Capsule().fill(bg))
    }
    var fg: Color {
        switch tone {
        case .plain: return Palette.ink2
        case .mint: return Palette.accent
        case .gold: return Palette.goldInk
        case .green: return .white
        case .wrong: return Palette.wrong
        }
    }
    var bg: Color {
        switch tone {
        case .plain: return Palette.surface2
        case .mint: return Palette.mintSoft
        case .gold: return Palette.goldSoft
        case .green: return Palette.green
        case .wrong: return Palette.wrongSoft
        }
    }
}

struct ProgressBar: View {
    var value: Double
    var gold = false
    var height: CGFloat = 8
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.mint.opacity(0.4))
                Capsule()
                    .fill(gold ? AnyShapeStyle(LinearGradient(colors: [Palette.gold, Palette.theme.highlight.mix(.black, 0.1).color], startPoint: .leading, endPoint: .trailing))
                               : AnyShapeStyle(Palette.green))
                    .frame(width: max(value > 0 ? height : 0, g.size.width * min(1, max(0, value))))
                    .animation(.spring(response: 0.5, dampingFraction: 0.85), value: value)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel("Прогресс")
        .accessibilityValue("\(Int(min(1, max(0, value)) * 100)) процентов")
    }
}

struct RingProgress: View {
    var value: Double
    var lineWidth: CGFloat = 8
    var body: some View {
        ZStack {
            Circle().stroke(Palette.mint.opacity(0.45), lineWidth: lineWidth)
            Circle().trim(from: 0, to: max(0.001, min(1, value)))
                .stroke(value >= 1 ? Palette.gold : Palette.green, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.6, dampingFraction: 0.85), value: value)
        }
    }
}

struct SectionTitle: View {
    var title: String
    var ar: String? = nil
    var trailing: AnyView? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.title3.weight(.bold)).foregroundStyle(Palette.ink)
            if let ar { Text(ar).font(Fonts.ar(16)).foregroundStyle(Palette.ink2) }
            Spacer()
            trailing
        }
        .padding(.top, 8)
    }
}

/// Заголовок экрана под навигационной панелью: арабское название и пояснение.
struct PageIntro: View {
    var ar: String?
    var sub: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let ar { Text(ar).font(Fonts.ar(22)).foregroundStyle(Palette.accent) }
            if let sub { Text(sub).font(.subheadline).foregroundStyle(Palette.ink2).fixedSize(horizontal: false, vertical: true) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StatTile: View {
    var value: String
    var label: String
    var icon: String? = nil
    var iconTint: Color = Palette.accent
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).foregroundStyle(iconTint) }
                Text(value).font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(Palette.ink).minimumScaleFactor(0.6).lineLimit(1)
            }
            Text(label).font(.caption).foregroundStyle(Palette.ink2).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(18, padding: 14)
    }
}

struct Notice: View {
    var text: String
    var icon = "info.circle"
    var tone: ChipTone = .mint
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).foregroundStyle(tone == .gold ? Palette.goldInk : tone == .wrong ? Palette.wrong : Palette.accent)
            RichText(text).font(.footnote).foregroundStyle(Palette.ink)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(tone == .gold ? Palette.goldSoft : tone == .wrong ? Palette.wrongSoft : Palette.mintSoft))
    }
}

/// Строка-ссылка в стеклянном списке.
struct NavRow<Label: View>: View {
    var route: Route
    @ViewBuilder var label: Label
    var body: some View {
        NavigationLink(value: route) {
            HStack(spacing: 12) {
                label
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.ink2.opacity(0.6))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Арабский текст

/// Арабский текст справа налево.
struct ArabicText: View {
    var text: String
    var size: CGFloat = 28
    var bold = false
    var quran = false
    var color: Color = Palette.ink
    var align: TextAlignment = .center
    var body: some View {
        Text(text)
            .font(quran ? Fonts.quran(size) : Fonts.ar(size, bold: bold))
            .foregroundStyle(color)
            .multilineTextAlignment(align)
            .environment(\.layoutDirection, .rightToLeft)
            .lineSpacing(quran ? size * 0.35 : size * 0.12)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(text)
    }
}

/// Арабский + подсказка чтения по настройке (русская / латиница / нет — тогда по нажатию).
struct ArHint: View {
    var ar: String
    var tr: String?
    var size: CGFloat = 26
    @State private var peek = false
    var body: some View {
        let mode = Store.shared.state.settings.translit
        VStack(spacing: 2) {
            ArabicText(text: ar, size: size)
            if let tr {
                if mode == "none" {
                    Button(peek ? tr : "подсказка") { peek.toggle() }
                        .font(.caption).foregroundStyle(Palette.accent).buttonStyle(.plain)
                } else {
                    Text(Arabic.hint(tr, mode: mode)).font(.caption.italic()).foregroundStyle(Palette.accent)
                }
            }
        }
    }
}

/// Русский текст с вкраплениями арабского: арабские фрагменты — шрифтом Amiri.
struct RichText: View {
    var text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(Rich.attributed(text)) }
}

enum Rich {
    private static let re = try! NSRegularExpression(pattern: "[\\u0600-\\u06FF\\u0750-\\u077F\\uFB50-\\uFDFF\\uFE70-\\uFEFF](?:[\\u0600-\\u06FF\\u0750-\\u077F\\uFB50-\\uFDFF\\uFE70-\\uFEFF\\u200D ]*[\\u0600-\\u06FF\\u0750-\\u077F\\uFB50-\\uFDFF\\uFE70-\\uFEFF])?")
    static func attributed(_ s: String) -> AttributedString {
        var out = AttributedString()
        let ns = s as NSString
        var pos = 0
        for m in re.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            if m.range.location > pos { out += AttributedString(ns.substring(with: NSRange(location: pos, length: m.range.location - pos))) }
            var a = AttributedString("\u{2067}" + ns.substring(with: m.range).replacingOccurrences(of: " ", with: "\u{00A0}") + "\u{2069}")
            a.font = Fonts.ar(19)
            out += a
            pos = m.range.location + m.range.length
        }
        if pos < ns.length { out += AttributedString(ns.substring(from: pos)) }
        return out
    }
    /// Текст без разметки (для виджетов и уведомлений).
    static func plain(_ s: String) -> String { s }
}

// MARK: - Кнопка озвучки

struct SpeakButton: View {
    var text: String
    var label: String? = nil
    var size: CGFloat = 40
    var body: some View {
        let speaking = Speech.shared.speakingText == text
        Button {
            Haptic.tap()
            Speech.shared.toggle(text)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: speaking ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                    .symbolEffect(.variableColor.iterative, isActive: speaking)
                    .font(.system(size: size * 0.4, weight: .semibold))
                if let label { Text(label).font(.subheadline.weight(.semibold)) }
            }
            .foregroundStyle(speaking ? .white : Palette.accent)
            .frame(minWidth: size, minHeight: size)
            .padding(.horizontal, label == nil ? 0 : 14)
            .background { if speaking { Capsule().fill(Palette.green) } }
            .glassCapsule(tint: speaking ? Palette.green : Palette.mint.opacity(0.3), interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(speaking ? "Остановить" : "Слушать")
    }
}

// MARK: - Список в стекле

struct GlassList<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .glassCard(20, padding: 0)
    }
}

struct ListRowDivider: View {
    var body: some View { Divider().overlay(Palette.line).padding(.leading, 16) }
}

// MARK: - Экран с фоном и прокруткой

struct Screen<Content: View>: View {
    var title: String
    var large = true
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) { content }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .background(AppBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(large ? .large : .inline)
    }
}

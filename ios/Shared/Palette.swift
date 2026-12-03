import SwiftUI
import Observation
#if canImport(UIKit)
import UIKit
#endif

// Палитра Dália с цветовыми темами.
// Каждая тема — три цвета: основной (акцент), вторичный (мягкие плашки), выделение (важные детали).
// Фон, карточки, текст и линии смешиваются из этих же цветов — без новых оттенков и без неона.
// Тема по умолчанию — «Изумруд»: #2F6252, #B2D3C0, #ECC77D.

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// Цвет в виде RGB для смешивания.
struct RGB: Hashable {
    var r: Double, g: Double, b: Double
    init(_ hex: UInt32) {
        r = Double((hex >> 16) & 0xFF) / 255; g = Double((hex >> 8) & 0xFF) / 255; b = Double(hex & 0xFF) / 255
    }
    init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
    /// Смесь с другим цветом: t = 0 — этот цвет, t = 1 — другой.
    func mix(_ o: RGB, _ t: Double) -> RGB { RGB(r: r + (o.r - r) * t, g: g + (o.g - g) * t, b: b + (o.b - b) * t) }
    static let white = RGB(0xFFFFFF)
    static let black = RGB(0x000000)
    static let paper = RGB(0xF8F6EE)
    static let night = RGB(0x0E1412)
    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: 1) }
    #if canImport(UIKit)
    var ui: UIColor { UIColor(red: r, green: g, blue: b, alpha: 1) }
    #endif
}

struct AppTheme: Identifiable, Hashable {
    let id: String
    let name: String
    let note: String
    let primary: RGB
    let secondary: RGB
    let highlight: RGB
    /// Тёмная тема для «Ночи» — фон всегда тёмный.
    var alwaysDark = false
    /// Иконка, которая подходит к теме.
    let icon: String

    static let all: [AppTheme] = [
        AppTheme(id: "emerald", name: "Изумруд", note: "Фирменная тема Dália", primary: RGB(0x2F6252), secondary: RGB(0xB2D3C0), highlight: RGB(0xECC77D), icon: "AppIcon"),
        AppTheme(id: "sage", name: "Шалфей", note: "Светлая зелень и мёд", primary: RGB(0x5E7D63), secondary: RGB(0xCFDCC8), highlight: RGB(0xE3B96B), icon: "Sage"),
        AppTheme(id: "sand", name: "Песок", note: "Тёплая терракота и золото", primary: RGB(0x8A5A3B), secondary: RGB(0xE8D5B5), highlight: RGB(0xD9A955), icon: "Sand"),
        AppTheme(id: "olive", name: "Олива", note: "Оливковая роща и янтарь", primary: RGB(0x5B6237), secondary: RGB(0xD6D9B5), highlight: RGB(0xD9A441), icon: "Olive"),
        AppTheme(id: "rose", name: "Роза пустыни", note: "Приглушённая слива и пудра", primary: RGB(0x6E4A5E), secondary: RGB(0xE6CCD3), highlight: RGB(0xE5BF84), icon: "Rose"),
        AppTheme(id: "lagoon", name: "Лагуна", note: "Глубокая бирюза и песок", primary: RGB(0x2E5E66), secondary: RGB(0xB9D6D8), highlight: RGB(0xE6C27A), icon: "Cobalt"),
        AppTheme(id: "night", name: "Ночь", note: "Тёмная тема с золотом", primary: RGB(0x2E5266), secondary: RGB(0xB9D2DB), highlight: RGB(0xE6C27A), alwaysDark: true, icon: "Night"),
    ]
    static func by(_ id: String?) -> AppTheme { all.first { $0.id == id } ?? all[0] }
}

/// Выбранная тема. Хранится в общей группе — виджеты используют ту же тему.
@Observable
final class ThemeStore {
    static let shared = ThemeStore()
    static let key = "dalia.theme"
    var current: AppTheme {
        didSet { AppGroup.defaults.set(current.id, forKey: Self.key) }
    }
    init() { current = AppTheme.by(AppGroup.defaults.string(forKey: Self.key)) }
    /// Перечитать (виджеты — при каждой отрисовке).
    func reload() {
        let t = AppTheme.by(AppGroup.defaults.string(forKey: Self.key))
        if t != current { current = t }
    }
}

enum Palette {
    static var theme: AppTheme { ThemeStore.shared.current }

    private static func adaptive(_ light: RGB, _ dark: RGB) -> Color {
        let t = theme
        #if canImport(UIKit)
        return Color(UIColor { tc in (t.alwaysDark || tc.userInterfaceStyle == .dark) ? dark.ui : light.ui })
        #else
        return light.color
        #endif
    }

    // Бренд темы
    static var green: Color { theme.primary.color }
    static var mint: Color { theme.secondary.color }
    static var gold: Color { theme.highlight.color }

    // Производные
    /// Акцент, читаемый на фоне: в тёмном режиме — светлее.
    static var accent: Color { adaptive(theme.primary, theme.primary.mix(.white, 0.5)) }
    /// Выделение для текста и иконок (на светлом фоне чистое золото слишком бледное).
    static var goldInk: Color { adaptive(theme.highlight.mix(.black, 0.32), theme.highlight) }
    static var mintSoft: Color { adaptive(theme.secondary.mix(.white, 0.62), theme.primary.mix(.night, 0.62)) }
    static var goldSoft: Color { adaptive(theme.highlight.mix(.white, 0.72), theme.highlight.mix(.night, 0.75)) }
    static var background: Color { adaptive(RGB.paper.mix(theme.secondary, 0.14), theme.primary.mix(.night, 0.86)) }
    static var surface: Color { adaptive(RGB(0xFFFEFA).mix(theme.secondary, 0.04), theme.primary.mix(.night, 0.76)) }
    static var surface2: Color { adaptive(RGB.white.mix(theme.secondary, 0.22), theme.primary.mix(.night, 0.68)) }
    /// Основной текст — глубокий оттенок основного цвета, а не чёрный.
    static var ink: Color { adaptive(theme.primary.mix(.black, 0.55), RGB.white.mix(theme.secondary, 0.12)) }
    static var ink2: Color { adaptive(theme.primary.mix(RGB(0x6B6B6B), 0.6), RGB.white.mix(theme.secondary, 0.35).mix(.black, 0.25)) }
    static var line: Color { adaptive(RGB.white.mix(theme.secondary, 0.38), theme.primary.mix(.night, 0.6)) }

    /// Ошибка — приглушённый терракотовый во всех темах.
    static var wrong: Color { adaptive(RGB(0xB3604F), RGB(0xD98C7B)) }
    static var wrongSoft: Color { adaptive(RGB(0xF6E4DE), RGB(0x3A2622)) }

    /// Цвет для UIKit (вкладки, переключатели).
    #if canImport(UIKit)
    static var uiPrimary: UIColor { theme.primary.ui }
    #endif
}

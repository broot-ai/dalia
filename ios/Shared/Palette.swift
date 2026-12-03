import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Палитра Dália. Три цвета бренда — и только их оттенки:
//   Primary Green #2F6252 — главный акцент;
//   Mint Green    #B2D3C0 — вторичные элементы;
//   Warm Gold     #ECC77D — важные детали (серия, цель, «Дальше»).
// Фон и текст — тёплые нейтральные, смешанные из этих же цветов, без новых оттенков.

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    /// Цвет для светлой и тёмной темы.
    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        #if canImport(UIKit)
        return Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
        #else
        return Color(hex: light)
        #endif
    }
}

#if canImport(UIKit)
extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}
#endif

enum Palette {
    // Бренд
    static let green = Color(hex: 0x2F6252)
    static let mint = Color(hex: 0xB2D3C0)
    static let gold = Color(hex: 0xECC77D)

    // Производные (смесь бренда с белым/чёрным)
    /// Акцент, читаемый на фоне: в тёмной теме — светлее.
    static let accent = Color.adaptive(light: 0x2F6252, dark: 0x8FC1A6)
    /// Золото для текста и иконок (на светлом фоне чистое золото слишком бледное).
    static let goldInk = Color.adaptive(light: 0xA9812F, dark: 0xECC77D)
    /// Мягкий мятный фон плашек.
    static let mintSoft = Color.adaptive(light: 0xE4EFE8, dark: 0x22382F)
    static let goldSoft = Color.adaptive(light: 0xF8EDD3, dark: 0x3A3322)

    /// Фон экрана: тёплый «бумажный» с лёгкой зеленцой.
    static let background = Color.adaptive(light: 0xF6F4EC, dark: 0x101A16)
    /// Фон карточек.
    static let surface = Color.adaptive(light: 0xFFFEFA, dark: 0x18241F)
    static let surface2 = Color.adaptive(light: 0xEEF3EE, dark: 0x1F2E28)
    /// Основной текст — глубокий зелёный, а не чёрный.
    static let ink = Color.adaptive(light: 0x1B332B, dark: 0xEAF1EC)
    static let ink2 = Color.adaptive(light: 0x5B6F67, dark: 0xA3B5AC)
    static let line = Color.adaptive(light: 0xDCE5DF, dark: 0x2B3B34)

    /// Ошибка — приглушённый терракотовый (не яркий красный, чтобы не ломать гармонию).
    static let wrong = Color.adaptive(light: 0xB3604F, dark: 0xD98C7B)
    static let wrongSoft = Color.adaptive(light: 0xF6E4DE, dark: 0x3A2622)
}

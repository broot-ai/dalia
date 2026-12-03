import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif
import AppIntents

// Live Activities для Dynamic Island и экрана блокировки.
// 1) «Цель дня» — сколько XP осталось до цели и сколько времени до конца дня (серия не сгорит).
// 2) «Чтец» — какая сура и какой аят звучат сейчас; кнопка пауза/продолжить прямо на острове.

struct DailyGoalAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var xp: Int
        var goal: Int
        var streak: Int
        var nextTitle: String
    }
    /// Полночь: до неё нужно успеть, чтобы серия не прервалась.
    var endOfDay: Date
}

struct RecitationAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var ayah: Int          // 0 — басмала; -1 — запись целой суры
        var total: Int
        var playing: Bool
    }
    var suraNumber: Int
    var suraTitle: String
    var suraArabic: String
    var reciter: String
}

/// Мост к плееру приложения. Кнопка на острове выполняется в процессе приложения.
enum RecitationBridge {
    @MainActor static var toggle: (() -> Void)?
    @MainActor static var stop: (() -> Void)?
}

@available(iOS 17.0, *)
struct ToggleRecitationIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Пауза / продолжить"
    static var openAppWhenRun: Bool = false
    func perform() async throws -> some IntentResult {
        await MainActor.run { RecitationBridge.toggle?() }
        return .result()
    }
}

@available(iOS 17.0, *)
struct StopRecitationIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Остановить чтеца"
    static var openAppWhenRun: Bool = false
    func perform() async throws -> some IntentResult {
        await MainActor.run { RecitationBridge.stop?() }
        return .result()
    }
}

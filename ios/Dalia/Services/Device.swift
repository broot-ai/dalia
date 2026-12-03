import Foundation
import UIKit
import UserNotifications
import ActivityKit

// Настройки устройства, системные настройки iOS (Settings.bundle), напоминания, Dynamic Island, иконка.

/// Настройки только этого телефона (в аккаунт не синхронизируются).
enum Prefs {
    static var d: UserDefaults { .standard }
    static func register() {
        d.register(defaults: [
            "remindersOn": false, "reminderHour": 19, "streakReminder": true,
            "liveActivities": true, "haptics": true,
            "translit": "ru", "dailyGoal": 30, "speechRate": 0.8, "arScale": 1.0,
            "reciter": "ar.alafasy", "quranRate": 1.0, "showTranslation": true, "theme": "system",
        ])
    }
    static var remindersOn: Bool { get { d.bool(forKey: "remindersOn") } set { d.set(newValue, forKey: "remindersOn") } }
    static var reminderHour: Int { get { d.integer(forKey: "reminderHour") } set { d.set(newValue, forKey: "reminderHour") } }
    static var streakReminder: Bool { get { d.bool(forKey: "streakReminder") } set { d.set(newValue, forKey: "streakReminder") } }
    static var liveActivities: Bool { get { d.bool(forKey: "liveActivities") } set { d.set(newValue, forKey: "liveActivities") } }
    static var haptics: Bool { get { d.bool(forKey: "haptics") } set { d.set(newValue, forKey: "haptics") } }
}

/// Двусторонняя связь с разделом «Настройки → Dália» в iOS.
/// Приложение пишет значения туда при каждом изменении; при возвращении в приложение
/// значения, которые пользователь поменял в «Настройках», переносятся в прогресс (и в аккаунт).
enum SettingsBridge {
    private static let keys = ["translit", "dailyGoal", "speechRate", "arScale", "reciter", "quranRate", "showTranslation", "theme"]
    private static func mirrorKey(_ k: String) -> String { "mirror." + k }

    private static func values(_ s: Settings) -> [String: Any] {
        ["translit": s.translit, "dailyGoal": s.dailyGoal, "speechRate": s.rate, "arScale": s.arScale,
         "reciter": s.reciter, "quranRate": s.quranRate, "showTranslation": s.showTranslation, "theme": s.theme]
    }
    private static func same(_ a: Any?, _ b: Any?) -> Bool {
        switch (a, b) {
        case let (x as String, y as String): return x == y
        case let (x as Bool, y as Bool): return x == y
        case let (x as NSNumber, y as NSNumber): return abs(x.doubleValue - y.doubleValue) < 0.0001
        default: return a == nil && b == nil
        }
    }

    /// Записать текущие настройки в «Настройки iOS».
    static func export(_ s: Settings) {
        let d = UserDefaults.standard
        for (k, v) in values(s) {
            if !same(d.object(forKey: k), v) { d.set(v, forKey: k) }
            d.set(v, forKey: mirrorKey(k))
        }
    }

    /// Перенести изменения, сделанные в «Настройках iOS».
    static func importChanges(into store: Store) {
        let d = UserDefaults.standard
        var changed: [String: Any] = [:]
        for k in keys {
            let cur = d.object(forKey: k)
            if d.object(forKey: mirrorKey(k)) != nil, !same(cur, d.object(forKey: mirrorKey(k))), let cur { changed[k] = cur }
        }
        guard !changed.isEmpty else { return }
        store.setSettings { s in
            if let v = changed["translit"] as? String { s.translit = v }
            if let v = changed["dailyGoal"] as? NSNumber { s.dailyGoal = v.intValue }
            if let v = changed["speechRate"] as? NSNumber { s.rate = v.doubleValue }
            if let v = changed["arScale"] as? NSNumber { s.arScale = v.doubleValue }
            if let v = changed["reciter"] as? String, Catalog.shared.reciters.contains(where: { $0.id == v }) { s.reciter = v }
            if let v = changed["quranRate"] as? NSNumber { s.quranRate = v.doubleValue }
            if let v = changed["showTranslation"] as? Bool { s.showTranslation = v }
            if let v = changed["theme"] as? String { s.theme = v }
        }
        export(store.state.settings)
    }
}

// MARK: - Напоминания

enum Reminders {
    static let center = UNUserNotificationCenter.current()

    static func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Пересобрать расписание по текущему прогрессу.
    static func reschedule(_ s: AppState) {
        center.removePendingNotificationRequests(withIdentifiers: ["daily", "streak-today", "streak-tomorrow"])
        guard Prefs.remindersOn else { return }

        let daily = UNMutableNotificationContent()
        daily.title = "Время арабского"
        daily.body = dailyText(s)
        daily.sound = .default
        daily.userInfo = ["link": "dalia://continue"]
        daily.threadIdentifier = "dalia"
        var dc = DateComponents(); dc.hour = Prefs.reminderHour; dc.minute = 0
        center.add(UNNotificationRequest(identifier: "daily", content: daily, trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)))

        guard Prefs.streakReminder else { return }
        let cal = Calendar.current
        let streakHour = max(Prefs.reminderHour + 2, 21) > 23 ? 23 : max(Prefs.reminderHour + 2, 21)
        let goalDone = s.todayXp >= s.settings.dailyGoal
        // Сегодня — только если цель ещё не выполнена и серия есть
        if !goalDone, s.streak > 0, let t = cal.date(bySettingHour: streakHour, minute: 0, second: 0, of: Date()), t > Date() {
            center.add(UNNotificationRequest(identifier: "streak-today", content: streakContent(s.streak),
                                             trigger: UNCalendarNotificationTrigger(dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute], from: t), repeats: false)))
        }
        // Завтра — на случай, если приложение не откроют
        if let tm = cal.date(byAdding: .day, value: 1, to: Date()), let t = cal.date(bySettingHour: streakHour, minute: 0, second: 0, of: tm) {
            let st = max(s.streak, 1)
            center.add(UNNotificationRequest(identifier: "streak-tomorrow", content: streakContent(st),
                                             trigger: UNCalendarNotificationTrigger(dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute], from: t), repeats: false)))
        }
    }

    private static func dailyText(_ s: AppState) -> String {
        if let p = s.openLessonPos, let l = Catalog.shared.lessonById[p.id] { return "Продолжим урок «\(Rich.plain(l.title))» с шага \(p.step + 1). Пять минут — и цель ближе." }
        if s.dueCount > 0 { return "Пора повторить: \(s.dueCount) \(plural(s.dueCount, "элемент", "элемента", "элементов")). Это пара минут." }
        if let n = s.nextLesson { return "Следующий урок: «\(Rich.plain(n.title))», около \(n.minutes) мин." }
        return "Почитайте Коран с чтецом или повторите слова."
    }
    private static func streakContent(_ streak: Int) -> UNMutableNotificationContent {
        let c = UNMutableNotificationContent()
        c.title = "Серия \(streak) \(plural(streak, "день", "дня", "дней")) 🔥"
        c.body = "Сегодня ещё нет занятий. Один короткий урок — и серия продолжится."
        c.sound = .default
        c.userInfo = ["link": "dalia://continue"]
        c.threadIdentifier = "dalia"
        return c
    }
}

// MARK: - Dynamic Island: цель дня

enum GoalActivity {
    private static var current: Activity<DailyGoalAttributes>? {
        Activity<DailyGoalAttributes>.activities.first { $0.activityState == .active }
    }

    /// Показать/обновить цель дня на острове (только пока приложение открыто — так требует iOS).
    static func sync(_ s: AppState) {
        guard Prefs.liveActivities, ActivityAuthorizationInfo().areActivitiesEnabled else { endAll(); return }
        let target = s.openLessonPos.flatMap { Catalog.shared.lessonById[$0.id] } ?? s.nextLesson
        let state = DailyGoalAttributes.ContentState(xp: s.todayXp, goal: s.settings.dailyGoal, streak: s.streak,
                                                     nextTitle: target.map { Rich.plain($0.title) } ?? "Повторение")
        let midnight = Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400)
        if let a = current {
            if a.attributes.endOfDay != midnight { Task { await a.end(nil, dismissalPolicy: .immediate) }; start(state, midnight); return }
            if state.xp >= state.goal {
                Task { await a.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: .after(Date().addingTimeInterval(30 * 60))) }
            } else {
                Task { await a.update(ActivityContent(state: state, staleDate: midnight)) }
            }
            return
        }
        // Новый остров — только если цель ещё не выполнена
        if state.xp < state.goal { start(state, midnight) }
    }
    private static func start(_ state: DailyGoalAttributes.ContentState, _ midnight: Date) {
        _ = try? Activity.request(attributes: DailyGoalAttributes(endOfDay: midnight),
                                  content: ActivityContent(state: state, staleDate: midnight))
    }
    static func endAll() {
        for a in Activity<DailyGoalAttributes>.activities { Task { await a.end(nil, dismissalPolicy: .immediate) } }
    }
}

// MARK: - Иконка приложения

struct AppIconOption: Identifiable, Hashable {
    let id: String          // имя в каталоге; "AppIcon" — основная
    let title: String
    let subtitle: String
    var iconName: String? { id == "AppIcon" ? nil : id }
    var preview: String { "Preview" + id }

    static let all: [AppIconOption] = [
        .init(id: "AppIcon", title: "Розетта", subtitle: "Основная"),
        .init(id: "Enamel", title: "Эмаль", subtitle: "Изумрудное стекло"),
        .init(id: "Arch", title: "Арка", subtitle: "Свет внутри"),
        .init(id: "Cobalt", title: "Кобальт", subtitle: "Роспись по керамике"),
        .init(id: "Saffron", title: "Шафран", subtitle: "Тёплая терракота"),
        .init(id: "Sage", title: "Шалфей", subtitle: "К теме «Шалфей»"),
        .init(id: "Sand", title: "Песок", subtitle: "К теме «Песок»"),
        .init(id: "Olive", title: "Олива", subtitle: "К теме «Олива»"),
        .init(id: "Rose", title: "Роза пустыни", subtitle: "К теме «Роза пустыни»"),
        .init(id: "Night", title: "Ночь", subtitle: "К теме «Ночь»"),
        .init(id: "Crescent", title: "Полумесяц", subtitle: "Золото на изумруде"),
        .init(id: "Calligraphy", title: "Каллиграфия", subtitle: "Имя «داليا» шрифтом Amiri"),
    ]
}

enum AppIcon {
    @MainActor static var currentId: String { UIApplication.shared.alternateIconName ?? "AppIcon" }
    @MainActor static func set(_ o: AppIconOption) async -> String? {
        guard UIApplication.shared.supportsAlternateIcons else { return "Эта версия iOS не поддерживает смену иконки." }
        do { try await UIApplication.shared.setAlternateIconName(o.iconName); return nil }
        catch { return "Не удалось сменить иконку: \(error.localizedDescription)" }
    }
}

enum Haptic {
    static func tap() { if Prefs.haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred() } }
    static func success() { if Prefs.haptics { UINotificationFeedbackGenerator().notificationOccurred(.success) } }
    static func error() { if Prefs.haptics { UINotificationFeedbackGenerator().notificationOccurred(.error) } }
}

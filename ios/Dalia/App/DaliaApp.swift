import SwiftUI
import UserNotifications

@main
struct DaliaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @Environment(\.scenePhase) private var phase
    @State private var router = Router.shared
    private let store = Store.shared

    init() {
        Prefs.register()
        Speech.shared.rate = Store.shared.state.settings.rate
        SettingsBridge.export(Store.shared.state.settings)
        var lastSettings = Store.shared.state.settings
        var lastSchedule = Date.distantPast
        Store.shared.listeners.append { _ in
            let s = Store.shared.state
            if s.settings != lastSettings {
                lastSettings = s.settings
                Speech.shared.rate = s.settings.rate
                SettingsBridge.export(s.settings)
            }
            GoalActivity.sync(s)
            if Date().timeIntervalSince(lastSchedule) > 30 {
                lastSchedule = Date()
                Reminders.reschedule(s)
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(router)
                .tint(Palette.accent)
                .preferredColorScheme(scheme)
                .onOpenURL { router.handle($0) }
                .task { await Cloud.shared.start() }
        }
        .onChange(of: phase) { _, p in
            switch p {
            case .active:
                SettingsBridge.importChanges(into: store)
                GoalActivity.sync(store.state)
                Reminders.reschedule(store.state)
                store.refreshWidgets()
                Task { await TelegramLogin.shared.checkOnce() }
                if Cloud.shared.signedIn && Cloud.shared.phase != .conflict { Task { await Cloud.shared.reconcile() } }
            case .background:
                store.saveNow()
                Cloud.shared.flush()
            default: break
            }
        }
    }

    private var scheme: ColorScheme? {
        if ThemeStore.shared.current.alwaysDark { return .dark }
        switch store.state.settings.theme {
        case "light", "sepia": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ app: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        _ = Recitation.shared
        return true
    }
    func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        if let s = r.notification.request.content.userInfo["link"] as? String, let u = URL(string: s) {
            await MainActor.run { Router.shared.handle(u) }
        }
    }
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

// MARK: - Навигация

enum AppTab: Hashable { case home, learn, practice, quran, profile }

@Observable
final class Router {
    static let shared = Router()
    var tab: AppTab = .home
    /// Сура, открытая сейчас на экране чтения (там своя панель чтеца — мини-плеер не нужен).
    var readingSura: Int?
    /// Открытый экран джуза (там свои кнопки «Пауза/Стоп»).
    var readingJuz: Int?
    var home = NavigationPath()
    var learn = NavigationPath()
    var practice = NavigationPath()
    var quran = NavigationPath()
    var profile = NavigationPath()

    func tab(for r: Route) -> AppTab {
        switch r {
        case .practice, .review, .flashcards, .speak: return .practice
        case .quran, .sura, .quranStage, .shortSuras, .juz: return .quran
        case .progress, .settings, .account, .iconPicker, .about, .reminders: return .profile
        default: return tab == .home ? .home : .learn
        }
    }

    /// Открыть экран: на своей вкладке, поверх уже открытых.
    func open(_ r: Route, onTab t: AppTab? = nil) {
        let target = t ?? tab(for: r)
        tab = target
        switch target {
        case .home: home.append(r)
        case .learn: learn.append(r)
        case .practice: practice.append(r)
        case .quran: quran.append(r)
        case .profile: profile.append(r)
        }
    }
    /// Закрыть верхний экран текущей вкладки. false — если закрывать нечего.
    @discardableResult func pop() -> Bool {
        switch tab {
        case .home: guard !home.isEmpty else { return false }; home.removeLast()
        case .learn: guard !learn.isEmpty else { return false }; learn.removeLast()
        case .practice: guard !practice.isEmpty else { return false }; practice.removeLast()
        case .quran: guard !quran.isEmpty else { return false }; quran.removeLast()
        case .profile: guard !profile.isEmpty else { return false }; profile.removeLast()
        }
        return true
    }
    func popToRoot(_ t: AppTab) {
        switch t {
        case .home: home = NavigationPath()
        case .learn: learn = NavigationPath()
        case .practice: practice = NavigationPath()
        case .quran: quran = NavigationPath()
        case .profile: profile = NavigationPath()
        }
    }

    /// Ссылки dalia://… из виджетов, уведомлений, Dynamic Island и бота.
    func handle(_ url: URL) {
        guard url.scheme == "dalia" else { return }
        let host = url.host ?? ""
        let s = Store.shared.state
        switch host {
        case "continue":
            popToRoot(.home); tab = .home
            if let p = s.openLessonPos { home.append(Route.lesson(p.id)) }
            else if let n = s.nextLesson { home.append(Route.lesson(n.id)) }
        case "review":
            popToRoot(.practice); tab = .practice
            if s.dueCount > 0 { practice.append(Route.review(.due)) }
        case "quran":
            popToRoot(.quran); tab = .quran
            if let n = Int(url.lastPathComponent), (1...114).contains(n) { quran.append(Route.sura(n)) }
        case "word-of-day":
            popToRoot(.home); tab = .home
            home.append(Route.word(WordOfDay.word().id))
        case "auth-return":
            Task { await TelegramLogin.shared.checkOnce() }
        default:
            tab = .home
        }
    }
}

/// Свайп от левого края «назад» работает везде — и на экранах без панели навигации (урок, повторение).
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }
    public func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}

/// Закрыть экран: снять его со стека вкладки (надёжно для экранов без панели навигации).
@MainActor func closeScreen(_ dismiss: DismissAction) {
    if !Router.shared.pop() { dismiss() }
}

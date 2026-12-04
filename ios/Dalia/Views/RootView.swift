import SwiftUI

struct RootView: View {
    @Environment(Router.self) private var router

    var body: some View {
        // Повторное нажатие на текущую вкладку возвращает к её началу
        let sel = Binding<AppTab>(get: { router.tab }, set: { t in
            if t == router.tab { withAnimation { router.popToRoot(t) } }
            router.tab = t
        })
        @Bindable var r = router
        TabView(selection: sel) {
            stack($r.home) { HomeView() }
                .tabItem { Label("Главная", systemImage: "house.fill") }.tag(AppTab.home)
            stack($r.learn) { LearnView() }
                .tabItem { Label("Учёба", systemImage: "book.fill") }.tag(AppTab.learn)
            stack($r.practice) { PracticeView() }
                .tabItem { Label("Практика", systemImage: "arrow.triangle.2.circlepath") }.tag(AppTab.practice)
            stack($r.quran) { QuranHomeView() }
                .tabItem { Label("Коран", systemImage: "book.closed.fill") }.tag(AppTab.quran)
            stack($r.profile) { ProfileView() }
                .tabItem { Label("Профиль", systemImage: "person.crop.circle.fill") }.tag(AppTab.profile)
        }
        .modifier(TabBarMinimize())
        #if DEBUG
        .task { DebugHooks.apply(router) }
        #endif
    }

    private func stack<V: View>(_ path: Binding<NavigationPath>, @ViewBuilder _ root: () -> V) -> some View {
        NavigationStack(path: path) {
            root()
                .navigationDestination(for: Route.self) { RouteView(route: $0) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { MiniPlayerSlot() }
    }
}

private struct TabBarMinimize: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) { content.tabBarMinimizeBehavior(.onScrollDown) } else { content }
    }
}

/// Экран по маршруту.
struct RouteView: View {
    let route: Route
    var body: some View {
        switch route {
        case .learn: LearnView()
        case .alphabet: AlphabetView()
        case .rules: RulesView()
        case .makharij: MakharijView()
        case .makhrajView(let k): MakhrajVariantView(kind: k)
        case .letter(let id): LetterView(id: id)
        case .hamza: Screen(title: "Хамза") { HamzaCard() }
        case .lesson(let id): LessonView(id: id).id(id)
        case .practice: PracticeView()
        case .review(let m): ReviewSessionView(mode: m)
        case .flashcards: FlashcardsView()
        case .speak: SpeakView()
        case .dictionary: DictionaryView()
        case .word(let id): WordView(id: id)
        case .quran: QuranHomeView()
        case let .sura(n, a, m): SuraReaderView(n: n, focusAyah: a, mode: m).id("\(n)-\(a ?? 0)-\(m?.rawValue ?? "")")
        case .quranStage(let id): QuranStageView(id: id)
        case .shortSuras: ShortSurasView()
        case .juz(let n): JuzView(n: n)
        case .tajweed: TajweedIndexView()
        case .tajweedLesson(let id): TajweedLessonView(id: id).id(id)
        case .grammar: GrammarIndexView()
        case .grammarLesson(let id): GrammarLessonView(id: id).id(id)
        case .progress: ProfileView()
        case .settings: SettingsView()
        case .account: AccountView()
        case .iconPicker: IconPickerView()
        case .about: AboutView()
        case .reminders: RemindersView()
        }
    }
}

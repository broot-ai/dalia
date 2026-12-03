import SwiftUI
import Charts
import UniformTypeIdentifiers

struct ProfileView: View {
    var body: some View {
        let s = Store.shared.state
        let cloud = Cloud.shared
        Screen(title: "Профиль") {
            // Аккаунт
            NavigationLink(value: Route.account) {
                HStack(spacing: 14) {
                    ZStack {
                        Circle().fill(cloud.signedIn ? Palette.green : Palette.mintSoft)
                        Image(systemName: cloud.signedIn ? "paperplane.fill" : "person.fill").font(.title3).foregroundStyle(cloud.signedIn ? .white : Palette.accent)
                    }
                    .frame(width: 52, height: 52)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(cloud.signedIn ? cloud.account : (s.name.isEmpty ? "Без аккаунта" : s.name)).font(.headline).foregroundStyle(Palette.ink)
                        Text(cloud.signedIn ? syncText(cloud) : "Войдите через Telegram, чтобы прогресс не потерялся").font(.footnote).foregroundStyle(Palette.ink2)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Palette.ink2.opacity(0.6))
                }
                .glassCard(24, interactive: true)
            }
            .buttonStyle(.plain)

            RankCard()

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                StatTile(value: "\(s.streak)", label: "дней подряд", icon: "flame.fill", iconTint: Palette.goldInk)
                let mins = s.days.values.reduce(0) { $0 + $1.seconds } / 60
                StatTile(value: "\(mins) мин", label: "время обучения", icon: "clock")
                let done = Catalog.shared.allLessons.filter { s.isDone($0.id) }
                StatTile(value: "\(done.count)/\(Catalog.shared.allLessons.count)", label: "уроков чтения", icon: "book")
                StatTile(value: "\(s.srs.filter { ($0.key.hasPrefix("W:") || $0.key.hasPrefix("R:")) && $0.value.isLearned }.count)", label: "слов выучено", icon: "text.book.closed")
                let avg = done.isEmpty ? 0 : done.reduce(0) { $0 + (s.lessons[$1.id]?.best ?? 0) } / done.count
                StatTile(value: "\(avg)%", label: "средняя точность", icon: "target")
                StatTile(value: "\(s.mistakes.count)", label: "в «Моих ошибках»", icon: "xmark.circle")
            }

            SectionTitle(title: "Активность за 2 недели")
            ActivityChart().glassCard(22)

            SectionTitle(title: "Достижения")
            AchievementsGrid()

            SectionTitle(title: "Модули")
            VStack(spacing: 12) {
                ForEach(Catalog.shared.curriculum.units) { u in
                    let n = u.lessons.filter { s.isDone($0.id) }.count
                    VStack(alignment: .leading, spacing: 6) {
                        HStack { Text(u.title).font(.subheadline); Spacer(); Text("\(n)/\(u.lessons.count)").font(.caption).foregroundStyle(Palette.ink2) }
                        ProgressBar(value: Double(n) / Double(max(1, u.lessons.count)), height: 6)
                    }
                }
            }
            .glassCard(22)

            let ll = Set(s.learnedLetters.map(\.char))
            SectionTitle(title: "Буквы", trailing: AnyView(Text("\(ll.count) из 28 выучено").font(.footnote).foregroundStyle(Palette.ink2)))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(Catalog.shared.letters) { l in
                    NavigationLink(value: Route.letter(l.id)) {
                        ArabicText(text: l.char, size: 24, color: ll.contains(l.char) ? Palette.ink : Palette.ink2.opacity(0.4))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(RoundedRectangle(cornerRadius: 12).fill(ll.contains(l.char) ? Palette.mintSoft : Color.clear))
                    }.buttonStyle(.plain)
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            .glassCard(22, padding: 10)

            SectionTitle(title: "Приложение")
            GlassList {
                NavRow(route: .settings) { rowLabel("gearshape.fill", "Настройки, напоминания, оформление") }.padding(14)
                ListRowDivider()
                NavRow(route: .about) { rowLabel("info.circle.fill", "О Dália и источники") }.padding(14)
            }
        }
    }

    private func syncText(_ c: Cloud) -> String {
        switch c.phase {
        case .syncing: return "Синхронизация…"
        case .synced: return "Прогресс сохранён в аккаунте"
        case .error: return c.message.isEmpty ? "Нет связи с аккаунтом" : c.message
        case .conflict: return "Нужно выбрать, какой прогресс оставить"
        case .off: return "Telegram"
        }
    }
}

func rowLabel(_ icon: String, _ t: String) -> some View {
    HStack(spacing: 12) {
        Image(systemName: icon).foregroundStyle(Palette.accent).frame(width: 28)
        Text(t).foregroundStyle(Palette.ink)
    }
}

struct RankCard: View {
    var body: some View {
        let s = Store.shared.state
        let r = Journey.rank(s.xp)
        let lvl = Journey.current(s)
        HStack(spacing: 16) {
            ZStack {
                RingProgress(value: r.progress, lineWidth: 8)
                VStack(spacing: 0) {
                    Text("\(r.rank)").font(.system(.title, design: .rounded).weight(.bold)).foregroundStyle(Palette.ink)
                    Text("ранг").font(.caption2).foregroundStyle(Palette.ink2)
                }
            }
            .frame(width: 76, height: 76)
            VStack(alignment: .leading, spacing: 6) {
                Chip(text: "Уровень \(lvl.n) · \(lvl.title)", tone: .gold)
                Text("\(s.xp) XP").font(.title3.weight(.bold)).foregroundStyle(Palette.ink)
                Text("до следующего ранга \(max(0, r.to - s.xp)) XP").font(.footnote).foregroundStyle(Palette.ink2)
            }
            Spacer(minLength: 0)
        }
        .glassCard(24)
    }
}

struct AchievementsGrid: View {
    var body: some View {
        let list = Journey.achievements(Store.shared.state)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(list) { a in
                VStack(spacing: 6) {
                    Image(systemName: a.icon).font(.title2)
                        .foregroundStyle(a.got ? Palette.goldInk : Palette.ink2.opacity(0.4))
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(a.got ? Palette.goldSoft : Palette.surface2))
                    Text(a.title).font(.caption.weight(.semibold)).foregroundStyle(a.got ? Palette.ink : Palette.ink2).multilineTextAlignment(.center).lineLimit(2)
                    Text(a.desc).font(.caption2).foregroundStyle(Palette.ink2).multilineTextAlignment(.center).lineLimit(2)
                }
                .frame(maxWidth: .infinity, minHeight: 128, alignment: .top)
                .glassCard(18, padding: 10)
                .opacity(a.got ? 1 : 0.75)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(a.title): \(a.desc). \(a.got ? "Получено" : "Ещё нет")")
            }
        }
    }
}

struct ActivityChart: View {
    var body: some View {
        let s = Store.shared.state
        let days: [(date: Date, xp: Int)] = (0..<14).map { i in
            let d = Calendar.current.date(byAdding: .day, value: i - 13, to: Date())!
            return (d, s.days[AppState.dayKey(d)]?.xp ?? 0)
        }
        Chart(days, id: \.date) { d in
            BarMark(x: .value("День", d.date, unit: .day), y: .value("XP", d.xp))
                .foregroundStyle(d.xp >= s.settings.dailyGoal ? Palette.gold : Palette.green)
                .cornerRadius(5)
        }
        .chartXAxis { AxisMarks(values: .stride(by: .day, count: 2)) { _ in AxisValueLabel(format: .dateTime.day()) } }
        .chartYAxis { AxisMarks(position: .leading) }
        .frame(height: 150)
        .accessibilityLabel("XP по дням за две недели")
    }
}

// MARK: - Аккаунт

struct AccountView: View {
    @State private var confirmDelete = false
    var body: some View {
        let cloud = Cloud.shared
        let tg = TelegramLogin.shared
        Screen(title: "Аккаунт", large: false) {
            if cloud.signedIn {
                VStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 54)).foregroundStyle(Palette.green)
                    Text(cloud.account).font(.title2.weight(.bold))
                    Text("Вход через Telegram").font(.footnote).foregroundStyle(Palette.ink2)
                    HStack(spacing: 6) {
                        Circle().fill(cloud.phase == .synced ? Palette.green : cloud.phase == .error ? Palette.wrong : Palette.gold).frame(width: 8, height: 8)
                        Text(statusText(cloud)).font(.footnote).foregroundStyle(Palette.ink2)
                    }
                }
                .frame(maxWidth: .infinity)
                .glassCard(28, padding: 24)
                if cloud.phase == .conflict { ConflictCard() }
                if !cloud.message.isEmpty { Notice(text: cloud.message) }
                Button { Task { await cloud.pushNow(); await cloud.reconcile() } } label: { Label("Синхронизировать сейчас", systemImage: "arrow.triangle.2.circlepath") }
                    .buttonStyle(SecondaryButtonStyle())
                Button { Task { await cloud.signOut() } } label: { Text("Выйти") }.buttonStyle(SecondaryButtonStyle())
                Button(role: .destructive) { confirmDelete = true } label: { Text("Удалить данные из аккаунта") }
                    .font(.subheadline).tint(Palette.wrong).frame(maxWidth: .infinity).padding(.top, 6)
                Text("Прогресс на этом телефоне останется. Удаляется только копия на сервере и сам аккаунт.").font(.caption).foregroundStyle(Palette.ink2)
            } else {
                LoginCard()
                if !cloud.message.isEmpty { Notice(text: cloud.message) }
            }
        }
        .confirmationDialog("Удалить прогресс из аккаунта?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) { Task { await cloud.deleteRemote() } }
        } message: { Text("Это нельзя отменить. На телефоне прогресс сохранится.") }
        .sheet(isPresented: Binding(get: { tg.showWebFallback }, set: { tg.showWebFallback = $0 })) {
            NavigationStack {
                TelegramWidgetLoginView { json in Task { await tg.widgetLogin(json) } }
                    .ignoresSafeArea(edges: .bottom)
                    .navigationTitle("Вход через Telegram")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { tg.showWebFallback = false } } }
            }
        }
    }
    private func statusText(_ c: Cloud) -> String {
        switch c.phase {
        case .syncing: return "Синхронизация…"
        case .synced: return c.lastSync.map { "Сохранено · \($0.formatted(date: .omitted, time: .shortened))" } ?? "Сохранено"
        case .error: return "Нет связи — прогресс хранится на телефоне"
        case .conflict: return "Разный прогресс на телефоне и в аккаунте"
        case .off: return "Не подключено"
        }
    }
}

/// Экран входа: кнопка Telegram строго по центру.
struct LoginCard: View {
    var body: some View {
        let tg = TelegramLogin.shared
        VStack(spacing: 18) {
            Image("Logo").resizable().scaledToFit().frame(width: 88, height: 88)
            VStack(spacing: 6) {
                Text("Сохраняйте прогресс").font(.title2.weight(.bold)).multilineTextAlignment(.center)
                Text("Войдите через Telegram — без пароля. Прогресс будет на iPhone и на сайте Dália.")
                    .font(.subheadline).foregroundStyle(Palette.ink2).multilineTextAlignment(.center)
            }
            Button {
                Haptic.tap()
                Task { await tg.start() }
            } label: {
                HStack(spacing: 10) {
                    if tg.phase == .starting { ProgressView().tint(.white) }
                    else { Image(systemName: "paperplane.fill") }
                    Text("Войти через Telegram")
                }
            }
            .buttonStyle(PrimaryButtonStyle(full: false))
            .frame(maxWidth: .infinity, alignment: .center)

            switch tg.phase {
            case .waiting:
                VStack(spacing: 8) {
                    HStack(spacing: 8) { ProgressView(); Text("Ждём подтверждения в Telegram…").font(.subheadline) }
                    Text("В чате с @\(Cloud.shared.botName) нажмите «Да, войти» и вернитесь сюда.").font(.caption).foregroundStyle(Palette.ink2).multilineTextAlignment(.center)
                    Button("Отмена") { tg.cancel() }.font(.footnote)
                }
            case .failed(let m):
                Notice(text: m, icon: "exclamationmark.triangle", tone: .gold)
            case .success:
                Label("Вход выполнен", systemImage: "checkmark.circle.fill").foregroundStyle(Palette.accent)
            default:
                EmptyView()
            }
            Text("Можно заниматься и без аккаунта: прогресс хранится на телефоне.").font(.caption).foregroundStyle(Palette.ink2).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .glassCard(28, padding: 24)
    }
}

struct ConflictCard: View {
    var body: some View {
        let cloud = Cloud.shared
        let s = Store.shared.state
        VStack(alignment: .leading, spacing: 10) {
            Text("На телефоне и в аккаунте разный прогресс").font(.headline)
            Text("На телефоне: \(s.xp) XP, \(s.lessons.values.filter(\.done).count) уроков. Какой оставить?").font(.footnote).foregroundStyle(Palette.ink2)
            if let r = cloud.remoteSavedAt { Text("В аккаунте — сохранение от \(Date(ms: r).formatted(date: .abbreviated, time: .shortened)).").font(.footnote).foregroundStyle(Palette.ink2) }
            Button("Оставить с телефона") { Task { await cloud.resolveConflict(keepRemote: false) } }.buttonStyle(PrimaryButtonStyle())
            Button("Загрузить из аккаунта") { Task { await cloud.resolveConflict(keepRemote: true) } }.buttonStyle(SecondaryButtonStyle())
        }
        .glassCard(22, tint: Palette.gold.opacity(0.25))
    }
}

// MARK: - Оформление: тема и иконка

struct IconPickerView: View {
    @State private var current = "AppIcon"
    @State private var error: String?
    private var theme: AppTheme { ThemeStore.shared.current }

    var body: some View {
        Screen(title: "Оформление", large: false) {
            SectionTitle(title: "Цветовая тема")
            Text("Меняет цвета всего приложения и виджетов. Прогресс не затрагивается.").font(.footnote).foregroundStyle(Palette.ink2)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(AppTheme.all) { t in
                    Button {
                        Haptic.tap()
                        withAnimation(.easeInOut(duration: 0.3)) { ThemeStore.shared.current = t }
                        Store.shared.refreshWidgets()
                    } label: { ThemeCard(t: t, selected: theme.id == t.id) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Тема \(t.name)")
                    .accessibilityAddTraits(theme.id == t.id ? [.isButton, .isSelected] : .isButton)
                }
            }
            if current != theme.icon, let o = AppIconOption.all.first(where: { $0.id == theme.icon }) {
                Button { Task { @MainActor in await pick(o) } } label: {
                    Label("Поставить иконку «\(o.title)» к теме", systemImage: "app.badge")
                }
                .buttonStyle(SecondaryButtonStyle())
            }

            SectionTitle(title: "Иконка приложения")
            Text("iOS покажет подтверждение смены иконки.").font(.footnote).foregroundStyle(Palette.ink2)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(AppIconOption.all) { o in
                    Button { Task { @MainActor in await pick(o) } } label: {
                        VStack(spacing: 6) {
                            Image(o.preview).resizable().scaledToFit().frame(width: 72, height: 72)
                                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(current == o.id ? Palette.green : .clear, lineWidth: 3).padding(-4))
                                .shadow(color: Palette.green.opacity(0.15), radius: 6, y: 3)
                            Text(o.title).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.8)
                            Image(systemName: current == o.id ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(current == o.id ? Palette.green : Palette.ink2.opacity(0.35)).font(.subheadline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .glassCard(20, tint: current == o.id ? Palette.mint.opacity(0.3) : nil, interactive: true, padding: 0)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Иконка \(o.title). \(o.subtitle)")
                }
            }
            if let error { Notice(text: error, tone: .gold) }
        }
        .onAppear { current = AppIcon.currentId }
    }

    @MainActor private func pick(_ o: AppIconOption) async {
        Haptic.tap()
        error = await AppIcon.set(o)
        current = AppIcon.currentId
    }
}

/// Мини-превью темы: фон, карточка, кнопка, плашка и звезда — в цветах темы.
struct ThemeCard: View {
    let t: AppTheme
    let selected: Bool
    var body: some View {
        let bg = t.alwaysDark ? t.primary.mix(.night, 0.86) : RGB.paper.mix(t.secondary, 0.14)
        let card = t.alwaysDark ? t.primary.mix(.night, 0.72) : RGB(0xFFFEFA)
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 14).fill(bg.color)
                Circle().fill(t.secondary.color.opacity(0.5)).frame(width: 60).blur(radius: 14).offset(x: -10, y: -10)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 4) {
                        Capsule().fill(t.highlight.mix(.white, 0.6).color).frame(width: 38, height: 10)
                        Spacer()
                        Image(systemName: "star.fill").font(.system(size: 10)).foregroundStyle(t.highlight.color)
                    }
                    RoundedRectangle(cornerRadius: 8).fill(card.color).frame(height: 26)
                        .overlay(alignment: .leading) { Capsule().fill(t.secondary.color).frame(width: 46, height: 8).padding(.leading, 8) }
                    Capsule().fill(t.primary.color).frame(height: 16)
                }
                .padding(10)
            }
            .frame(height: 96)
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(t.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                    Text(t.note).font(.caption2).foregroundStyle(Palette.ink2).lineLimit(1)
                }
                Spacer(minLength: 2)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? Palette.green : Palette.ink2.opacity(0.35))
            }
        }
        .padding(10)
        .glassCard(20, tint: selected ? Palette.mint.opacity(0.3) : nil, interactive: true, padding: 0)
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(selected ? Palette.green : .clear, lineWidth: 2))
    }
}

// MARK: - Напоминания и Dynamic Island

struct RemindersView: View {
    @State private var on = Prefs.remindersOn
    @State private var hour = Prefs.reminderHour
    @State private var streak = Prefs.streakReminder
    @State private var island = Prefs.liveActivities
    @State private var denied = false

    var body: some View {
        Form {
            Section {
                Toggle("Ежедневное напоминание", isOn: $on).tint(Palette.green)
                    .onChange(of: on) { _, v in
                        Task {
                            if v { let ok = await Reminders.requestPermission(); if !ok { denied = true; on = false; return } }
                            Prefs.remindersOn = on
                            Reminders.reschedule(Store.shared.state)
                        }
                    }
                if on {
                    Picker("Время", selection: $hour) { ForEach(6..<23) { Text(String(format: "%02d:00", $0)).tag($0) } }
                        .onChange(of: hour) { _, v in Prefs.reminderHour = v; Reminders.reschedule(Store.shared.state) }
                    Toggle("Спасти серию вечером", isOn: $streak).tint(Palette.green)
                        .onChange(of: streak) { _, v in Prefs.streakReminder = v; Reminders.reschedule(Store.shared.state) }
                }
            } header: { Text("Уведомления") } footer: {
                Text("Напоминание подскажет, что делать: продолжить урок, повторить слова или почитать Коран. Вечером — если сегодня ещё не занимались, а серия есть.")
            }
            if denied {
                Section { Text("Уведомления запрещены. Разрешите их: Настройки → Dália → Уведомления.").font(.footnote) }
            }
            Section {
                Toggle("Dynamic Island и экран блокировки", isOn: $island).tint(Palette.green)
                    .onChange(of: island) { _, v in Prefs.liveActivities = v; GoalActivity.sync(Store.shared.state) }
            } header: { Text("Живые активности") } footer: {
                Text("На острове — цель дня (сколько XP осталось и время до полуночи, чтобы серия не прервалась) и чтец Корана с кнопками пауза/стоп. iOS разрешает показать остров, только когда приложение открыто: Dália запускает его при каждом открытии, пока цель не выполнена.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .navigationTitle("Напоминания")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - О приложении

struct AboutView: View {
    var body: some View {
        let c = Catalog.shared
        Screen(title: "О Dália", large: false) {
            VStack(spacing: 8) {
                Image("Logo").resizable().scaledToFit().frame(width: 80, height: 80)
                Text("Dália — داليا").font(Fonts.brand(26))
                Text("Бесплатная платформа для изучения арабского: от первой буквы до чтения Корана. Без рекламы, подписок и обязательной регистрации.")
                    .font(.subheadline).foregroundStyle(Palette.ink2).multilineTextAlignment(.center)
                Text("Версия \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")").font(.caption).foregroundStyle(Palette.ink2)
            }
            .frame(maxWidth: .infinity)
            .glassCard(26, padding: 22)
            SectionTitle(title: "Источники")
            ForEach(c.sources.sources) { s in
                VStack(alignment: .leading, spacing: 4) {
                    Text(s.title).font(.subheadline.weight(.semibold))
                    Text(s.use).font(.caption).foregroundStyle(Palette.ink2)
                    Text(s.license).font(.caption2).foregroundStyle(Palette.accent)
                    if let u = s.url, let url = URL(string: u) { Link("Открыть ↗", destination: url).font(.caption) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(18, padding: 14)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Шрифты Amiri и Amiri Quran").font(.subheadline.weight(.semibold))
                Text("© Khaled Hosny и авторы Amiri · SIL Open Font License 1.1").font(.caption).foregroundStyle(Palette.ink2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(18, padding: 14)
            Text(c.sources.audio.current).font(.caption).foregroundStyle(Palette.ink2)
        }
    }
}

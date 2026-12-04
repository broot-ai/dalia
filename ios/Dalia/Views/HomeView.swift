import SwiftUI

struct HomeView: View {
    @Environment(Router.self) private var router
    private var store: Store { .shared }

    var body: some View {
        let s = store.state
        let c = Catalog.shared
        let nl = s.nextLesson
        let doneCount = c.allLessons.filter { s.isDone($0.id) }.count
        let pos = s.openLessonPos
        let target = pos.flatMap { c.lessonById[$0.id] } ?? nl
        let lvl = Journey.current(s)
        let wod = WordOfDay.word()

        Screen(title: "Dália") {
            // Приветствие
            HStack(spacing: 8) {
                Chip(text: "Уровень \(lvl.n) · \(lvl.title)", icon: "sparkles", tone: .gold)
                if !s.name.isEmpty { Text("Ас-саляму алейкум, \(s.name)").font(.footnote).foregroundStyle(Palette.ink2) }
            }

            // Главная карточка
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(pos != nil ? "Продолжим урок" : doneCount == 0 ? "Начнём с первой буквы" : nl != nil ? "Следующий шаг" : "Программа чтения пройдена")
                            .font(.title2.weight(.bold)).foregroundStyle(Palette.ink)
                        if let t = target {
                            Text(c.unitOfLesson[t.id]?.title ?? "").font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
                            RichText(t.title).font(.headline).foregroundStyle(Palette.ink)
                            Text(pos.map { "шаг \($0.step + 1) из \($0.total)" } ?? "~\(t.minutes) мин")
                                .font(.footnote).foregroundStyle(Palette.ink2)
                        }
                    }
                    Spacer(minLength: 8)
                    Image("Logo").resizable().scaledToFit().frame(width: 64, height: 64).opacity(0.9)
                }
                if let t = target {
                    Button { router.open(.lesson(t.id), onTab: .home) } label: {
                        Label(pos != nil ? "Продолжить" : doneCount == 0 ? "Начать" : "Продолжить", systemImage: "play.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                } else {
                    Button { router.open(lvl.route, onTab: .home) } label: { Text("К уровню «\(lvl.title)»") }
                        .buttonStyle(PrimaryButtonStyle())
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Программа чтения").font(.caption).foregroundStyle(Palette.ink2)
                        Spacer()
                        Text("\(doneCount) из \(c.allLessons.count) уроков").font(.caption).foregroundStyle(Palette.ink2)
                    }
                    ProgressBar(value: Double(doneCount) / Double(c.allLessons.count))
                }
            }
            .glassCard(26, padding: 18)

            // Статистика
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                GoalTile(xp: s.todayXp, goal: s.settings.dailyGoal)
                StatTile(value: "\(s.streak)", label: "\(plural(s.streak, "день", "дня", "дней")) подряд", icon: "flame.fill", iconTint: Palette.goldInk)
                StatTile(value: "\(s.wordsLearned)", label: "\(plural(s.wordsLearned, "слово", "слова", "слов")) освоено", icon: "character.book.closed")
                let all = s.lessons.values.filter(\.done).count
                StatTile(value: "\(all)", label: "\(plural(all, "занятие", "занятия", "занятий")) завершено во всех курсах", icon: "checkmark.seal")
            }

            // Повторение и слово дня
            Button { router.open(s.dueCount > 0 ? .review(.due) : .practice) } label: {
                HStack(spacing: 12) {
                    Image(systemName: "arrow.triangle.2.circlepath").font(.title3).foregroundStyle(Palette.accent)
                        .frame(width: 44, height: 44).background(Circle().fill(Palette.mintSoft))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Повторить сегодня").font(.headline).foregroundStyle(Palette.ink)
                        Text(s.dueCount > 0 ? "Пора повторить: \(s.dueCount). Это займёт пару минут." : "Сейчас повторять нечего. Новые элементы появятся после уроков.")
                            .font(.footnote).foregroundStyle(Palette.ink2).multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                    if s.dueCount > 0 { Chip(text: "\(s.dueCount)", tone: .gold) } else { Chip(text: "готово", icon: "checkmark", tone: .mint) }
                }
                .glassCard(22, interactive: true)
            }
            .buttonStyle(.plain)

            // Кнопка озвучки — отдельно от ссылки, чтобы нажатия не путались
            HStack(spacing: 12) {
                NavigationLink(value: Route.word(wod.id)) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Label("Слово дня", systemImage: "star.fill").font(.caption.weight(.bold)).foregroundStyle(Palette.goldInk)
                            Text(wod.ru).font(.headline).foregroundStyle(Palette.ink)
                            Text(wod.tr).font(.footnote.italic()).foregroundStyle(Palette.accent)
                        }
                        Spacer()
                        ArabicText(text: wod.ar, size: 34)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("word-of-day")
                SpeakButton(text: wod.ar, size: 38)
            }
            .glassCard(22)

            SectionTitle(title: "Путь обучения", trailing: AnyView(NavigationLink("Все уроки", value: Route.learn).font(.subheadline)))
            JourneyMap(compact: true)

            if !s.history.isEmpty {
                SectionTitle(title: "Недавние занятия")
                GlassList {
                    ForEach(Array(s.history.prefix(5).enumerated()), id: \.offset) { i, h in
                        let a = c.activity(h.lessonId)
                        if i > 0 { ListRowDivider() }
                        NavRow(route: a.route) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.accent)
                            RichText(a.title).font(.subheadline).foregroundStyle(Palette.ink).lineLimit(1)
                            Spacer(minLength: 4)
                            Text("\(h.score)% · \(Date(ms: h.at).formatted(.dateTime.day().month(.abbreviated)))").font(.caption).foregroundStyle(Palette.ink2)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 12)
                    }
                }
            }

            Text("Dália бесплатна: без рекламы, подписок и обязательной регистрации")
                .font(.caption).foregroundStyle(Palette.ink2).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.top, 8)
        }
    }
}

struct GoalTile: View {
    var xp: Int
    var goal: Int
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RingProgress(value: Double(xp) / Double(max(1, goal)), lineWidth: 6)
                Image(systemName: xp >= goal ? "checkmark" : "target").font(.caption.weight(.bold)).foregroundStyle(xp >= goal ? Palette.goldInk : Palette.accent)
            }
            .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(min(xp, 9999))").font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(Palette.ink)
                + Text("/\(goal)").font(.footnote).foregroundStyle(Palette.ink2)
                Text("цель дня, XP").font(.caption).foregroundStyle(Palette.ink2)
            }
            Spacer(minLength: 0)
        }
        .glassCard(18, padding: 14)
    }
}

/// Шесть уровней пути.
struct JourneyMap: View {
    var compact = false
    var body: some View {
        let levels = Journey.levels(Store.shared.state)
        let cur = Journey.current(Store.shared.state)
        VStack(spacing: 10) {
            ForEach(levels) { l in
                NavigationLink(value: l.route) {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle().fill(l.done >= l.total ? Palette.green : l.id == cur.id ? Palette.goldSoft : Palette.mintSoft)
                            if l.done >= l.total { Image(systemName: "checkmark").font(.headline).foregroundStyle(.white) }
                            else { Text("\(l.n)").font(.headline.weight(.bold)).foregroundStyle(l.id == cur.id ? Palette.goldInk : Palette.accent) }
                        }
                        .frame(width: 42, height: 42)
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(l.title).font(.headline).foregroundStyle(Palette.ink)
                                if l.id == cur.id { Chip(text: "сейчас", tone: .gold) }
                            }
                            if !compact { Text(l.subtitle).font(.footnote).foregroundStyle(Palette.ink2).multilineTextAlignment(.leading) }
                            ProgressBar(value: l.progress, gold: l.id == cur.id, height: 6)
                            Text("\(l.done) из \(l.total) \(l.unit)").font(.caption2).foregroundStyle(Palette.ink2)
                        }
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.ink2.opacity(0.6))
                    }
                    .glassCard(20, interactive: true, padding: 14)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

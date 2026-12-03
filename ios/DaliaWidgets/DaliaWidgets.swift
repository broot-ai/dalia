import WidgetKit
import SwiftUI
import ActivityKit
import AppIntents

// Виджеты Dália: рабочий стол (малый, средний, большой) и экран блокировки (круг, прямоугольник, строка),
// плюс Live Activities для Dynamic Island.

@main
struct DaliaWidgetBundle: WidgetBundle {
    var body: some Widget {
        GoalWidget()
        WordWidget()
        JourneyWidget()
        DailyGoalLiveActivity()
        RecitationLiveActivity()
    }
}

// MARK: - Данные

struct SnapEntry: TimelineEntry {
    let date: Date
    let s: WidgetSnapshot
}

struct SnapProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapEntry { SnapEntry(date: Date(), s: .preview) }
    func getSnapshot(in context: Context, completion: @escaping (SnapEntry) -> Void) {
        ThemeStore.shared.reload()
        let s = WidgetSnapshot.load()
        completion(SnapEntry(date: Date(), s: context.isPreview && s.updatedAt == .distantPast ? .preview : s.at(Date())))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapEntry>) -> Void) {
        ThemeStore.shared.reload()
        let now = Date()
        let base = WidgetSnapshot.load()
        // Сейчас и в каждую из ближайших полуночей: XP обнуляется, слово дня меняется.
        var entries = [SnapEntry(date: now, s: base.at(now))]
        var day = Calendar.current.startOfDay(for: now)
        for _ in 0..<3 {
            day = Calendar.current.date(byAdding: .day, value: 1, to: day)!
            entries.append(SnapEntry(date: day.addingTimeInterval(5), s: base.at(day.addingTimeInterval(5))))
        }
        completion(Timeline(entries: entries, policy: .after(Calendar.current.date(byAdding: .hour, value: 6, to: now)!)))
    }
}

// MARK: - Общие элементы

struct GoalRing: View {
    var progress: Double
    var lineWidth: CGFloat = 8
    var body: some View {
        ZStack {
            Circle().stroke(Palette.mint.opacity(0.45), lineWidth: lineWidth)
            Circle().trim(from: 0, to: max(0.001, progress))
                .stroke(progress >= 1 ? Palette.gold : Palette.green, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

struct WidgetBackground: View {
    var body: some View {
        LinearGradient(colors: [Palette.surface, Palette.mintSoft], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

extension View {
    @ViewBuilder func widgetBG() -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            containerBackground(for: .widget) { WidgetBackground() }
        } else {
            background(WidgetBackground())
        }
    }
}

// MARK: - Цель дня

struct GoalWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DaliaGoal", provider: SnapProvider()) { e in
            GoalWidgetView(e: e).widgetURL(DeepLink.continueLesson)
        }
        .configurationDisplayName("Цель дня")
        .description("XP за сегодня, серия дней и следующий урок.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct GoalWidgetView: View {
    @Environment(\.widgetFamily) var family
    let e: SnapEntry
    var s: WidgetSnapshot { e.s }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: s.goalProgress) {
                Image(systemName: "flame.fill")
            } currentValueLabel: {
                Text("\(min(s.todayXp, 999))")
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .widgetBG()
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label(s.goalDone ? "Цель выполнена" : "Цель дня", systemImage: s.goalDone ? "checkmark.seal.fill" : "target")
                    .font(.headline).widgetAccentable()
                Text("\(s.todayXp) из \(s.goal) XP · 🔥 \(s.streak)")
                Gauge(value: s.goalProgress) { EmptyView() }.gaugeStyle(.accessoryLinearCapacity)
            }
            .widgetBG()
        case .accessoryInline:
            Text("🔥 \(s.streak) · \(s.todayXp)/\(s.goal) XP").widgetBG()
        case .systemMedium:
            HStack(spacing: 16) {
                ring
                VStack(alignment: .leading, spacing: 6) {
                    Text(s.goalDone ? "Цель выполнена" : "Следующий шаг").font(.caption).foregroundStyle(Palette.ink2)
                    Text(s.nextTitle).font(.headline).foregroundStyle(Palette.ink).lineLimit(2)
                    if !s.nextSubtitle.isEmpty { Text(s.nextSubtitle).font(.caption).foregroundStyle(Palette.ink2).lineLimit(1) }
                    Spacer(minLength: 0)
                    HStack(spacing: 10) {
                        Label("\(s.streak)", systemImage: "flame.fill").foregroundStyle(Palette.goldInk)
                        if s.due > 0 { Label("\(s.due) повторить", systemImage: "arrow.triangle.2.circlepath").foregroundStyle(Palette.accent) }
                    }.font(.caption.weight(.semibold))
                }
                Spacer(minLength: 0)
            }
            .widgetBG()
        default:
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image("Logo").resizable().frame(width: 20, height: 20)
                    Spacer()
                    Label("\(s.streak)", systemImage: "flame.fill").font(.caption.weight(.bold)).foregroundStyle(Palette.goldInk)
                }
                Spacer(minLength: 0)
                ring.frame(maxWidth: .infinity)
                Spacer(minLength: 0)
                Text(s.goalDone ? "Цель выполнена" : "до цели \(max(0, s.goal - s.todayXp)) XP")
                    .font(.caption2.weight(.medium)).foregroundStyle(Palette.ink2).frame(maxWidth: .infinity)
            }
            .widgetBG()
        }
    }

    var ring: some View {
        ZStack {
            GoalRing(progress: s.goalProgress, lineWidth: 9)
            VStack(spacing: 0) {
                Text("\(s.todayXp)").font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(Palette.ink)
                Text("из \(s.goal)").font(.caption2).foregroundStyle(Palette.ink2)
            }
        }
        .frame(width: 78, height: 78)
    }
}

// MARK: - Слово дня

struct WordWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DaliaWord", provider: SnapProvider()) { e in
            WordWidgetView(s: e.s).widgetURL(URL(string: "dalia://word-of-day"))
        }
        .configurationDisplayName("Слово дня")
        .description("Новое арабское слово каждый день.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct WordWidgetView: View {
    @Environment(\.widgetFamily) var family
    let s: WidgetSnapshot
    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 0) {
                Text("Слово дня").font(.caption2).widgetAccentable()
                Text(s.wordAr).font(.system(size: 22, weight: .semibold)).environment(\.layoutDirection, .rightToLeft)
                Text("\(s.wordTr) — \(s.wordRu)").font(.caption).lineLimit(1)
            }
            .widgetBG()
        case .accessoryInline:
            Text("\(s.wordAr) — \(s.wordRu)").widgetBG()
        default:
            VStack(spacing: 6) {
                HStack {
                    Text("СЛОВО ДНЯ").font(.caption2.weight(.bold)).tracking(1.2).foregroundStyle(Palette.accent)
                    Spacer()
                    Image(systemName: "star.fill").font(.caption2).foregroundStyle(Palette.gold)
                }
                Spacer(minLength: 0)
                Text(s.wordAr)
                    .font(.system(size: family == .systemMedium ? 46 : 36, weight: .semibold))
                    .foregroundStyle(Palette.ink).minimumScaleFactor(0.5).lineLimit(1)
                Text(s.wordTr).font(.subheadline.italic()).foregroundStyle(Palette.accent)
                Text(s.wordRu).font(.footnote.weight(.medium)).foregroundStyle(Palette.ink2).lineLimit(2).multilineTextAlignment(.center)
                Spacer(minLength: 0)
            }
            .widgetBG()
        }
    }
}

// MARK: - Путь обучения

struct JourneyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DaliaJourney", provider: SnapProvider()) { e in
            JourneyWidgetView(s: e.s).widgetURL(DeepLink.continueLesson)
        }
        .configurationDisplayName("Путь обучения")
        .description("Уровень, программа чтения и повторение.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct JourneyWidgetView: View {
    @Environment(\.widgetFamily) var family
    let s: WidgetSnapshot
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image("Logo").resizable().frame(width: 22, height: 22)
                Text("Dália").font(.headline).foregroundStyle(Palette.ink)
                Spacer()
                Text("Уровень \(s.levelNumber)").font(.caption.weight(.bold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(Palette.goldSoft)).foregroundStyle(Palette.goldInk)
            }
            Text(s.levelTitle).font(.title3.weight(.semibold)).foregroundStyle(Palette.ink)
            bar(Double(s.levelDone) / Double(max(1, s.levelTotal)), "\(s.levelDone) из \(s.levelTotal)")
            if family == .systemLarge {
                Divider().overlay(Palette.line)
                row("Следующий урок", s.nextTitle, "book.fill")
                row("Повторить сегодня", s.due > 0 ? "\(s.due) \(plural(s.due, "элемент", "элемента", "элементов"))" : "всё повторено", "arrow.triangle.2.circlepath")
                row("Программа чтения", "\(s.lessonsDone) из \(s.lessonsTotal) уроков", "list.bullet")
                row("Серия", "\(s.streak) \(plural(s.streak, "день", "дня", "дней")) подряд", "flame.fill")
                Spacer(minLength: 0)
                HStack {
                    Text(s.wordAr).font(.system(size: 26, weight: .semibold))
                    Text("\(s.wordTr) — \(s.wordRu)").font(.footnote).foregroundStyle(Palette.ink2).lineLimit(1)
                }
            } else {
                HStack {
                    Label(s.nextTitle, systemImage: "book.fill").lineLimit(1)
                    Spacer()
                    Label("\(s.streak)", systemImage: "flame.fill").foregroundStyle(Palette.goldInk)
                }
                .font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
            }
        }
        .widgetBG()
    }

    func bar(_ v: Double, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.mint.opacity(0.45))
                    Capsule().fill(Palette.green).frame(width: max(6, g.size.width * min(1, v)))
                }
            }
            .frame(height: 8)
            Text(label).font(.caption2).foregroundStyle(Palette.ink2)
        }
    }
    func row(_ t: String, _ v: String, _ icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(Palette.accent).frame(width: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(t).font(.caption2).foregroundStyle(Palette.ink2)
                Text(v).font(.subheadline.weight(.medium)).foregroundStyle(Palette.ink).lineLimit(1)
            }
        }
    }
}

// MARK: - Live Activity: цель дня

struct DailyGoalLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DailyGoalAttributes.self) { ctx in
            // Экран блокировки
            HStack(spacing: 14) {
                ZStack {
                    GoalRing(progress: Double(ctx.state.xp) / Double(max(1, ctx.state.goal)), lineWidth: 7)
                    Image(systemName: "flame.fill").foregroundStyle(Palette.gold)
                }
                .frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text(ctx.state.xp >= ctx.state.goal ? "Цель дня выполнена" : "До цели \(max(0, ctx.state.goal - ctx.state.xp)) XP")
                        .font(.headline).foregroundStyle(Palette.ink)
                    Text("Серия \(ctx.state.streak) · \(ctx.state.nextTitle)").font(.caption).foregroundStyle(Palette.ink2).lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(timerInterval: Date()...ctx.attributes.endOfDay, countsDown: true)
                        .font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
                        .foregroundStyle(Palette.green).multilineTextAlignment(.trailing).frame(width: 90)
                    Text("до конца дня").font(.caption2).foregroundStyle(Palette.ink2)
                }
            }
            .padding(16)
            .activityBackgroundTint(Palette.surface.opacity(0.85))
            .activitySystemActionForegroundColor(Palette.green)
            .widgetURL(DeepLink.continueLesson)
        } dynamicIsland: { ctx in
            let p = Double(ctx.state.xp) / Double(max(1, ctx.state.goal))
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    ZStack { GoalRing(progress: p, lineWidth: 5); Image(systemName: "flame.fill").font(.caption).foregroundStyle(Palette.gold) }
                        .frame(width: 40, height: 40).padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("\(ctx.state.xp)/\(ctx.state.goal)").font(.headline).monospacedDigit().foregroundStyle(.white)
                        Text("XP").font(.caption2).foregroundStyle(Palette.mint)
                    }
                    .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(p >= 1 ? "Цель выполнена" : "Цель дня").font(.headline).foregroundStyle(.white)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Label(ctx.state.nextTitle, systemImage: "book.fill").lineLimit(1).foregroundStyle(Palette.mint)
                        Spacer()
                        Text(timerInterval: Date()...ctx.attributes.endOfDay, countsDown: true)
                            .monospacedDigit().foregroundStyle(Palette.gold).frame(width: 70, alignment: .trailing)
                    }
                    .font(.caption)
                }
            } compactLeading: {
                Image(systemName: "flame.fill").foregroundStyle(Palette.gold)
            } compactTrailing: {
                Text("\(ctx.state.xp)/\(ctx.state.goal)").monospacedDigit().font(.caption2.weight(.semibold)).foregroundStyle(Palette.mint)
            } minimal: {
                ZStack { GoalRing(progress: p, lineWidth: 3); Image(systemName: "flame.fill").font(.system(size: 9)).foregroundStyle(Palette.gold) }
            }
            .widgetURL(DeepLink.continueLesson)
            .keylineTint(Palette.gold)
        }
    }
}

// MARK: - Live Activity: чтец Корана

struct RecitationLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RecitationAttributes.self) { ctx in
            HStack(spacing: 14) {
                Image(systemName: "book.closed.fill").font(.title2).foregroundStyle(Palette.green)
                    .frame(width: 46, height: 46).background(Circle().fill(Palette.mint.opacity(0.5)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(ctx.attributes.suraTitle).font(.headline).foregroundStyle(Palette.ink)
                    Text("\(ayahLabel(ctx.state)) · \(ctx.attributes.reciter)").font(.caption).foregroundStyle(Palette.ink2).lineLimit(1)
                }
                Spacer()
                controls(ctx.state.playing, tint: Palette.green)
            }
            .padding(16)
            .activityBackgroundTint(Palette.surface.opacity(0.85))
            .widgetURL(URL(string: "dalia://quran/\(ctx.attributes.suraNumber)"))
        } dynamicIsland: { ctx in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "book.closed.fill").font(.title3).foregroundStyle(Palette.mint).padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(ctx.attributes.suraArabic).font(.headline).foregroundStyle(Palette.gold).lineLimit(1).padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 1) {
                        Text(ctx.attributes.suraTitle).font(.headline).foregroundStyle(.white).lineLimit(1)
                        Text(ctx.attributes.reciter).font(.caption2).foregroundStyle(Palette.mint).lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(ayahLabel(ctx.state)).font(.caption).foregroundStyle(.white.opacity(0.85))
                        Spacer()
                        controls(ctx.state.playing, tint: Palette.gold)
                    }
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                Image(systemName: ctx.state.playing ? "waveform" : "pause.fill").foregroundStyle(Palette.mint)
            } compactTrailing: {
                Text(ctx.state.ayah > 0 ? "\(ctx.state.ayah)" : "\(ctx.attributes.suraNumber)").font(.caption2.weight(.bold)).foregroundStyle(Palette.gold)
            } minimal: {
                Image(systemName: "waveform").foregroundStyle(Palette.mint)
            }
            .widgetURL(URL(string: "dalia://quran/\(ctx.attributes.suraNumber)"))
            .keylineTint(Palette.mint)
        }
    }

    func ayahLabel(_ s: RecitationAttributes.ContentState) -> String {
        if s.ayah < 0 { return "Сура целиком" }
        if s.ayah == 0 { return "Басмала" }
        return "Аят \(s.ayah) из \(s.total)"
    }

    @ViewBuilder func controls(_ playing: Bool, tint: Color) -> some View {
        HStack(spacing: 10) {
            Button(intent: ToggleRecitationIntent()) {
                Image(systemName: playing ? "pause.fill" : "play.fill")
            }
            .buttonStyle(.plain).font(.title3).foregroundStyle(tint)
            Button(intent: StopRecitationIntent()) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.plain).font(.body.weight(.semibold)).foregroundStyle(tint.opacity(0.8))
        }
    }
}

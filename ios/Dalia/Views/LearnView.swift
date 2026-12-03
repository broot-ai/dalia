import SwiftUI

struct LearnView: View {
    var body: some View {
        let s = Store.shared.state
        let c = Content.shared
        let nl = s.nextLesson
        Screen(title: "Учёба") {
            PageIntro(ar: "رِحْلَة التَّعَلُّم", sub: "Шесть уровней: от первой буквы до чтения Корана. Всё открыто — рекомендуем идти по порядку.")
            SectionTitle(title: "Шесть уровней")
            JourneyMap()

            SectionTitle(title: "Справочник")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                DirectionTile(route: .alphabet, icon: "character.book.closed", title: "Алфавит", ar: "الْحُرُوف", sub: "28 букв, формы, письмо")
                DirectionTile(route: .rules, icon: "text.book.closed", title: "Правила чтения", ar: "الْقِرَاءَة", sub: "огласовки и артикль")
                DirectionTile(route: .makharij, icon: "mouth", title: "Махаридж", ar: "مَخَارِج", sub: "где рождается звук")
                DirectionTile(route: .dictionary, icon: "character.book.closed.fill", title: "Словарь", ar: "الْقَامُوس", sub: "\(c.words.count) слов по темам")
                DirectionTile(route: .tajweed, icon: "waveform", title: "Таджвид", ar: "التَّجْوِيد", sub: "\(c.tajweed.lessons.count) уроков · примеры из аятов")
                DirectionTile(route: .grammar, icon: "textformat.abc", title: "Грамматика", ar: "النَّحْو", sub: "\(c.grammar.lessons.count) уроков · нахв и сарф")
            }

            SectionTitle(title: "Уроки чтения", trailing: AnyView(Text("уровни 1–2").font(.footnote).foregroundStyle(Palette.ink2)))
            ForEach(c.curriculum.units) { u in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(u.title).font(.headline).foregroundStyle(Palette.ink)
                        Spacer()
                        Text(u.titleAr).font(Fonts.ar(18)).foregroundStyle(Palette.accent)
                    }
                    .padding(.top, 6)
                    VStack(spacing: 0) {
                        ForEach(Array(u.lessons.enumerated()), id: \.element.id) { i, l in
                            if i > 0 { ListRowDivider() }
                            LessonNode(lesson: l, progress: s.lessons[l.id], current: nl?.id == l.id)
                        }
                    }
                    .glassCard(20, padding: 0)
                }
            }
        }
    }
}

struct DirectionTile: View {
    var route: Route
    var icon: String
    var title: String
    var ar: String
    var sub: String
    var body: some View {
        NavigationLink(value: route) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: icon).font(.title3).foregroundStyle(Palette.accent)
                    Spacer()
                    Text(ar).font(Fonts.ar(15)).foregroundStyle(Palette.ink2)
                }
                Text(title).font(.headline).foregroundStyle(Palette.ink)
                Text(sub).font(.caption).foregroundStyle(Palette.ink2).lineLimit(2).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
            .glassCard(20, interactive: true, padding: 14)
        }
        .buttonStyle(.plain)
    }
}

struct LessonNode: View {
    var lesson: Lesson
    var progress: LessonProgress?
    var current: Bool
    var body: some View {
        NavRow(route: .lesson(lesson.id)) {
            ZStack {
                Circle().fill(progress?.done == true ? Palette.green : current ? Palette.goldSoft : Palette.mintSoft)
                if progress?.done == true {
                    Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(.white)
                } else {
                    Text(iconText).font(Fonts.ar(20)).foregroundStyle(current ? Palette.goldInk : Palette.accent)
                }
            }
            .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    RichText(lesson.title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(2)
                    if current { Chip(text: "Дальше", tone: .gold) }
                }
                Text("\(lesson.subtitle) · ~\(lesson.minutes) мин\(progress?.done == true ? " · лучший результат \(progress!.best)%" : "")")
                    .font(.caption).foregroundStyle(Palette.ink2).lineLimit(2)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
    }
    /// Огласовку показываем на татвиле, чтобы она была видна.
    var iconText: String {
        if let s = lesson.icon.unicodeScalars.first, lesson.icon.unicodeScalars.count == 1, (0x064B...0x0652).contains(s.value) { return "\u{0640}" + lesson.icon }
        return lesson.icon
    }
}

import SwiftUI

struct DictionaryView: View {
    @State private var q = ""
    @State private var cat = "all"
    @State private var onlyFav = false

    private func norm(_ s: String) -> String {
        Arabic.stripHarakat(s).lowercased()
            .folding(options: [.diacriticInsensitive], locale: nil)
            .replacingOccurrences(of: "[ʿʾ\\-\\s]", with: "", options: .regularExpression)
    }

    var body: some View {
        let s = Store.shared.state
        let c = Catalog.shared
        let nq = norm(q)
        let list = c.words.filter { w in
            (cat == "all" || w.cat == cat) && (!onlyFav || s.favorites.contains(w.id)) &&
            (nq.isEmpty || norm(w.ar).contains(nq) || norm(w.tr).contains(nq) || w.ru.lowercased().contains(q.lowercased()) || w.en.lowercased().contains(q.lowercased()))
        }
        let learned = c.words.filter { s.srs["W:" + $0.id]?.isLearned == true }.count
        Screen(title: "Словарь") {
            PageIntro(ar: "الْقَامُوس", sub: "Проверенных слов сейчас: \(c.words.count) (цель первого уровня — 300). Выучено: \(learned).")
            ScrollView(.horizontal) {
                GlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        filterChip("Все темы", cat == "all") { cat = "all" }
                        filterChip("★ Избранное", onlyFav) { onlyFav.toggle() }
                        ForEach(c.vocab.categories.sorted { $0.value < $1.value }, id: \.key) { item in
                            filterChip(item.value, cat == item.key) { cat = cat == item.key ? "all" : item.key }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .scrollIndicators(.hidden)
            if onlyFav && !s.favorites.isEmpty {
                HStack {
                    Text("Мой словарь: \(s.favorites.count).").font(.subheadline)
                    Spacer()
                    NavigationLink("Повторить избранное", value: Route.review(.favorites)).font(.subheadline.weight(.semibold))
                }
                .padding(12).background(RoundedRectangle(cornerRadius: 14).fill(Palette.mintSoft))
            }
            if list.isEmpty {
                Notice(text: "Ничего не нашлось.")
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, w in
                        if i > 0 { ListRowDivider() }
                        NavRow(route: .word(w.id)) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(w.ru).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                                    if s.favorites.contains(w.id) { Image(systemName: "star.fill").font(.caption2).foregroundStyle(Palette.gold) }
                                    if s.srs["W:" + w.id]?.isLearned == true { Image(systemName: "checkmark.seal.fill").font(.caption2).foregroundStyle(Palette.accent) }
                                }
                                Text(w.tr).font(.caption.italic()).foregroundStyle(Palette.ink2)
                            }
                            Spacer(minLength: 8)
                            ArabicText(text: w.ar, size: 26)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 9)
                    }
                }
                .glassCard(20, padding: 0)
            }
            Text(c.vocab.note).font(.caption).foregroundStyle(Palette.ink2)
        }
        .searchable(text: $q, prompt: "Слово по-русски, по-арабски или транслитом")
    }

    private func filterChip(_ t: String, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button { Haptic.tap(); withAnimation(.snappy) { action() } } label: {
            Text(t).font(.subheadline.weight(.medium))
                .foregroundStyle(on ? .white : Palette.ink)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background { if on { Capsule().fill(Palette.green) } }
                .glassCapsule(tint: on ? Palette.green : nil, interactive: true)
        }
        .buttonStyle(.plain)
    }
}

struct WordView: View {
    let id: String
    var body: some View {
        let c = Catalog.shared
        if let w = c.wordById[id] {
            let fav = Store.shared.state.favorites.contains(id)
            Screen(title: w.ru, large: false) {
                VStack(spacing: 12) {
                    ArHint(ar: w.ar, tr: w.tr, size: 64)
                    HStack(spacing: 10) {
                        SpeakButton(text: w.ar, label: "Слушать", size: 44)
                        Button { Haptic.tap(); Store.shared.toggleFavorite(id) } label: {
                            Label(fav ? "В избранном" : "В избранное", systemImage: fav ? "star.fill" : "star")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(fav ? Palette.goldInk : Palette.accent)
                                .padding(.horizontal, 16).frame(height: 44)
                                .glassCapsule(tint: fav ? Palette.gold.opacity(0.35) : nil, interactive: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity)
                .glassCard(28, padding: 22)

                GlassList {
                    row("Без огласовок") { ArabicText(text: w.plain, size: 22) }
                    ListRowDivider(); row("Транслитерация") { Text(w.tr).italic().foregroundStyle(Palette.accent) }
                    ListRowDivider(); row("Перевод") { Text(w.ru) }
                    ListRowDivider(); row("English") { Text(w.en) }
                    ListRowDivider(); row("Часть речи") { Text(c.vocab.pos[w.pos] ?? w.pos) }
                    if let g = w.gender { ListRowDivider(); row("Род") { Text(g == "f" ? "женский" : "мужской") } }
                    if let p = w.plural { ListRowDivider(); row("Мн. число") { ArabicText(text: p, size: 22) } }
                    if let r = w.root { ListRowDivider(); row("Корень") { ArabicText(text: r, size: 22) } }
                    ListRowDivider(); row("Тема") { Text(c.vocab.categories[w.cat] ?? w.cat) }
                    ListRowDivider(); row("Уровень") { Text(c.vocab.levels.first { $0.id == w.level }?.name ?? "\(w.level)") }
                    ListRowDivider(); row("Проверка") { Text(w.status == "auto-checked" ? "проверено автоматически, ждёт проверки специалистом" : w.status).font(.caption) }
                }
                if let v = w.verb {
                    SectionTitle(title: "Формы глагола")
                    GlassList {
                        verbRow("Прошедшее (он)", w.ar, w.tr)
                        ListRowDivider(); verbRow("Настоящее-будущее (он)", v.present, v.presentTr)
                        ListRowDivider(); verbRow("Масдар", v.masdar, v.masdarTr)
                        ListRowDivider(); verbRow("Повелительное (ты, м.)", v.imperative, v.imperativeTr)
                    }
                    Text("Полное спряжение — в курсе грамматики (сарф).").font(.caption).foregroundStyle(Palette.ink2)
                }
            }
        } else {
            Screen(title: "Слово") { Notice(text: "Слово не найдено.") }
        }
    }
    private func row<V: View>(_ k: String, @ViewBuilder _ v: () -> V) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(k).font(.subheadline).foregroundStyle(Palette.ink2).frame(width: 130, alignment: .leading)
            Spacer(minLength: 4)
            v().font(.subheadline).foregroundStyle(Palette.ink).multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16).padding(.vertical, 11)
    }
    private func verbRow(_ k: String, _ ar: String, _ tr: String) -> some View {
        HStack(spacing: 10) {
            Text(k).font(.footnote).foregroundStyle(Palette.ink2)
            Spacer()
            ArHint(ar: ar, tr: tr, size: 24)
            SpeakButton(text: ar, size: 34)
        }
        .padding(.horizontal, 16).padding(.vertical, 9)
    }
}

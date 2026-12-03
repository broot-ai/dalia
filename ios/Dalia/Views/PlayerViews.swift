import SwiftUI

/// Панель чтеца в суре: выбор чтеца, воспроизведение, шаг по аятам, настройки повтора.
struct QuranPlayerPanel: View {
    let sura: Int
    let start: Int
    @Binding var showSettings: Bool

    var body: some View {
        let rec = Recitation.shared
        let s = Store.shared.state.settings
        let reciter = Catalog.shared.reciter(s.reciter)
        let here = rec.sura == sura && rec.status != .idle
        let playing = here && (rec.status == .playing || rec.status == .loading)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ReciterMenu()
                Spacer(minLength: 0)
                GlassIconButton(icon: "slider.horizontal.3", size: 40) { showSettings = true }
                    .accessibilityLabel("Настройки чтеца")
            }
            GlassGroup(spacing: 10) {
                HStack(spacing: 10) {
                    if reciter.byAyah {
                        GlassIconButton(icon: "backward.end.fill", size: 44) { here ? rec.step(-1) : play(from: max(1, start - 1)) }
                            .accessibilityLabel("Предыдущий аят")
                    }
                    Button {
                        Haptic.tap()
                        if here { rec.toggle() } else { play(from: reciter.byAyah ? start : 1) }
                    } label: {
                        HStack(spacing: 8) {
                            if here && rec.status == .loading { ProgressView().tint(.white) }
                            else { Image(systemName: playing ? "pause.fill" : "play.fill") }
                            Text(playing ? "Пауза" : here ? "Продолжить" : reciter.byAyah && start > 1 ? "С аята \(start)" : "Слушать суру")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("play-sura")
                    if reciter.byAyah {
                        GlassIconButton(icon: "forward.end.fill", size: 44) { here ? rec.step(1) : play(from: start + 1) }
                            .accessibilityLabel("Следующий аят")
                    }
                    if here { GlassIconButton(icon: "stop.fill", size: 44) { rec.stop() }.accessibilityLabel("Остановить") }
                }
            }
            if here {
                HStack(spacing: 6) {
                    Image(systemName: "waveform").symbolEffect(.variableColor.iterative, isActive: rec.status == .playing)
                    Text(rec.ayahLabel)
                    if s.ayahRepeat > 1 && rec.ayah != nil { Text("· повтор \(rec.rep + 1)/\(s.ayahRepeat)") }
                    if s.rangeRepeat > 1 { Text("· круг \(rec.lap + 1)/\(s.rangeRepeat)") }
                }
                .font(.footnote).foregroundStyle(Palette.accent)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("player-status")
                .accessibilityValue(rec.status == .playing ? "playing" : rec.status == .loading ? "loading" : "paused")
            }
            if rec.status == .error && rec.sura == sura, let e = rec.error {
                Notice(text: e, icon: "wifi.exclamationmark", tone: .wrong)
            }
            if !reciter.byAyah {
                Text("Этот чтец записан целыми сурами: без подсветки и повтора отдельных аятов.").font(.caption).foregroundStyle(Palette.ink2)
            }
        }
        .glassCard(24)
    }

    private func play(from a: Int) {
        let s = Store.shared.state.settings
        Recitation.shared.play(reciter: s.reciter, sura: sura,
                               .init(from: max(1, a), to: nil, single: false, repeatAyah: s.ayahRepeat, rangeRepeat: s.rangeRepeat, rate: s.quranRate, autoNext: s.autoNext))
    }
}

struct ReciterMenu: View {
    var body: some View {
        let c = Catalog.shared
        let r = c.reciter(Store.shared.state.settings.reciter)
        Menu {
            Section("По аятам — подсветка и повтор") {
                ForEach(c.reciters.filter(\.byAyah)) { x in pick(x, r) }
            }
            Section("Целыми сурами") {
                ForEach(c.reciters.filter { !$0.byAyah }) { x in pick(x, r) }
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "person.wave.2.fill").foregroundStyle(Palette.accent)
                VStack(alignment: .leading, spacing: 1) {
                    Text(r.ru).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
                    Text("\(r.style) · \(c.reciters.count) чтецов").font(.caption2).foregroundStyle(Palette.ink2)
                }
                Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(Palette.ink2)
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            .glassCapsule(interactive: true)
        }
    }
    private func pick(_ x: Reciter, _ cur: Reciter) -> some View {
        Button {
            Store.shared.setSettings { $0.reciter = x.id }
            if Recitation.shared.status != .idle { Recitation.shared.stop() }
        } label: {
            if x.id == cur.id { Label("\(x.ru) · \(x.style)", systemImage: "checkmark") } else { Text("\(x.ru) · \(x.style)") }
        }
    }
}

struct PlayerSettingsSheet: View {
    let sura: Int
    let start: Int
    @Environment(\.dismiss) private var dismiss
    @State private var from = 1
    @State private var to = 1

    var body: some View {
        let s = Store.shared.state.settings
        let total = Catalog.shared.ayahCount(sura)
        NavigationStack {
            Form {
                Section("Диапазон") {
                    Stepper("С аята \(from)", value: $from, in: 1...total).onChange(of: from) { _, v in if to < v { to = v } }
                    Stepper("По аят \(to)", value: $to, in: from...total)
                    Button { play() } label: { Label("Слушать аяты \(from)–\(to)", systemImage: "play.fill") }
                }
                Section {
                    Stepper("Повтор аята: \(s.ayahRepeat)×", value: Binding(get: { s.ayahRepeat }, set: { v in Store.shared.setSettings { $0.ayahRepeat = v }; Recitation.shared.setRepeat(v) }), in: 1...20)
                    Stepper("Повтор диапазона: \(s.rangeRepeat)×", value: Binding(get: { s.rangeRepeat }, set: { v in Store.shared.setSettings { $0.rangeRepeat = v }; Recitation.shared.setRangeRepeat(v) }), in: 1...20)
                } header: { Text("Заучивание") } footer: { Text("Аят звучит заданное число раз, затем следующий. Весь диапазон повторяется по кругу.") }
                Section("Скорость") {
                    Picker("Скорость", selection: Binding(get: { s.quranRate }, set: { v in Store.shared.setSettings { $0.quranRate = v }; Recitation.shared.setRate(v) })) {
                        ForEach([0.75, 0.9, 1.0, 1.25, 1.5], id: \.self) { Text(String(format: "%g×", $0)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    Toggle("После суры — следующая", isOn: Binding(get: { s.autoNext }, set: { v in Store.shared.setSettings { $0.autoNext = v }; Recitation.shared.setAutoNext(v) }))
                        .tint(Palette.green)
                }
                Section {
                    Text(Catalog.shared.recitersData.terms).font(.caption).foregroundStyle(Palette.ink2)
                }
            }
            .navigationTitle("Чтец")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
            .onAppear { from = max(1, min(start, total)); to = total }
        }
    }
    private func play() {
        let s = Store.shared.state.settings
        Recitation.shared.play(reciter: s.reciter, sura: sura, .init(from: from, to: to, single: false, repeatAyah: s.ayahRepeat, rangeRepeat: s.rangeRepeat, rate: s.quranRate, autoNext: false))
        dismiss()
    }
}

/// Мини-плеер над панелью вкладок, пока звучит чтец.
struct MiniPlayerSlot: View {
    @Environment(Router.self) private var router
    var body: some View {
        let rec = Recitation.shared
        if rec.status != .idle, let s = rec.sura, router.readingSura != s, rec.juz == nil || rec.juz != router.readingJuz {
            let r = Catalog.shared.reciter(rec.reciterId)
            HStack(spacing: 12) {
                Button { router.open(.sura(s, ayah: (rec.ayah ?? 0) > 0 ? rec.ayah : nil), onTab: .quran) } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "book.closed.fill").foregroundStyle(.white).frame(width: 36, height: 36).background(Circle().fill(Palette.green))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(Catalog.shared.suraTitle(s)).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
                            Text("\(rec.ayahLabel) · \(r.ru)").font(.caption2).foregroundStyle(Palette.ink2).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)
                if rec.status == .loading { ProgressView().frame(width: 36, height: 36) }
                else {
                    Button { Haptic.tap(); rec.toggle() } label: {
                        Image(systemName: rec.status == .playing ? "pause.fill" : "play.fill").font(.title3).foregroundStyle(Palette.accent).frame(width: 36, height: 36)
                    }.buttonStyle(.plain)
                }
                if r.byAyah {
                    Button { rec.step(1) } label: { Image(systemName: "forward.fill").foregroundStyle(Palette.accent).frame(width: 32, height: 36) }.buttonStyle(.plain)
                }
                Button { rec.stop() } label: { Image(systemName: "xmark").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink2).frame(width: 32, height: 36) }
                    .buttonStyle(.plain).accessibilityLabel("Закрыть плеер")
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .glassCard(26, interactive: true, padding: 0)
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

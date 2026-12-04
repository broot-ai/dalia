import SwiftUI
import AVFoundation

// Повторение по SM-2: разделы, сессия, карточки, «Послушай и повтори».

enum ReviewKeys {
    static func keys(_ m: ReviewMode, _ s: AppState) -> [String] {
        let e = s.srs
        switch m {
        case .due: return e.filter { $0.value.isDue }.sorted { $0.value.due < $1.value.due }.map(\.key)
        case .mistakes: return s.mistakes.map(\.key)
        case .hard: return e.filter { $0.value.isHard }.map(\.key)
        case .forgotten: return e.filter { $0.value.isForgotten }.map(\.key)
        case .learned: return e.filter { $0.value.isLearned }.map(\.key)
        case .favorites: return s.favorites.map { "W:" + $0 }
        case .new: return Catalog.shared.words.filter { s.srs["W:" + $0.id] == nil }.prefix(10).map { "W:" + $0.id }
        case .letters:
            let ll = s.learnedLetters
            return (ll.isEmpty ? Array(Catalog.shared.letters.prefix(6)) : ll).map { "L:" + $0.char }
        }
    }
}

struct PracticeView: View {
    var body: some View {
        let s = Store.shared.state
        Screen(title: "Практика") {
            PageIntro(ar: "تَدْرِيب", sub: "Повторение по алгоритму SM-2: элемент возвращается, когда вы начинаете его забывать.")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(ReviewMode.allCases) { m in
                    let n = ReviewKeys.keys(m, s).count
                    NavigationLink(value: Route.review(m)) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: m.icon).font(.title3).foregroundStyle(Palette.accent)
                                Spacer()
                                Chip(text: "\(n)", tone: m == .due && n > 0 ? .gold : .plain)
                            }
                            Text(m.title).font(.headline).foregroundStyle(Palette.ink)
                            Text(m.subtitle).font(.caption).foregroundStyle(Palette.ink2).lineLimit(2).multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, minHeight: 100, alignment: .topLeading)
                        .glassCard(20, interactive: n > 0, padding: 14)
                        .opacity(n > 0 ? 1 : 0.55)
                    }
                    .buttonStyle(.plain)
                    .disabled(n == 0)
                }
            }
            SectionTitle(title: "Ещё")
            NavigationLink(value: Route.flashcards) {
                practiceRow("rectangle.stack.fill", "Карточки", "Слово → вспомни перевод → оцени себя")
            }.buttonStyle(.plain)
            NavigationLink(value: Route.speak) {
                practiceRow("mic.fill", "Послушай и повтори", "Запиши себя и сравни с образцом")
            }.buttonStyle(.plain)
        }
    }
    private func practiceRow(_ icon: String, _ t: String, _ sub: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.title3).foregroundStyle(Palette.accent).frame(width: 44, height: 44).background(Circle().fill(Palette.mintSoft))
            VStack(alignment: .leading, spacing: 2) {
                Text(t).font(.headline).foregroundStyle(Palette.ink)
                Text(sub).font(.footnote).foregroundStyle(Palette.ink2)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Palette.ink2.opacity(0.6))
        }
        .glassCard(20, interactive: true)
    }
}

struct ReviewSessionView: View {
    let mode: ReviewMode
    @Environment(\.dismiss) private var dismiss
    @State private var exs: [Exercise] = []
    @State private var i = 0
    @State private var right = 0
    @State private var ready = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !ready {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
                } else if exs.isEmpty {
                    Notice(text: "Здесь пока пусто. Пройдите урок — и элементы появятся.")
                } else if i >= exs.count {
                    VStack(spacing: 14) {
                        Image(systemName: "sparkles").font(.system(size: 54)).foregroundStyle(Palette.gold).padding(.top, 30)
                        Text("Повторение завершено").font(.title.weight(.bold))
                        Text("Верно с первой попытки: \(right) из \(exs.count)").foregroundStyle(Palette.ink2)
                        Button("Ещё раз") { load() }.buttonStyle(PrimaryButtonStyle())
                        Button("К практике") { closeScreen(dismiss) }.buttonStyle(SecondaryButtonStyle())
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    SessionTopBar(value: Double(i) / Double(exs.count), counter: "\(i + 1)/\(exs.count)") { closeScreen(dismiss) }
                    Text(mode.title).font(.footnote).foregroundStyle(Palette.ink2)
                    let ex = exs[i]
                    ExerciseView(ex: ex, onAnswer: { ok in
                        if let k = ex.srsKey { Store.shared.grade(k, ok ? 4 : 1, label: ex.label) }
                        if ok { right += 1; Store.shared.addXp(2) }
                    }, onNext: { withAnimation { i += 1 } })
                    .id(ex.id)
                }
            }
            .padding(16)
        }
        .background(AppBackground())
        .toolbar(.hidden, for: .tabBar)
        .navigationBarBackButtonHidden(ready && !exs.isEmpty && i < exs.count)
        .navigationTitle(i >= exs.count || exs.isEmpty ? mode.title : "")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if !ready { load() } }
    }

    private func load() {
        var r = RNG()
        let keys = ReviewKeys.keys(mode, Store.shared.state).shuffled(using: &r).prefix(15)
        exs = keys.compactMap { Exercises.forKey($0, &r) }
        i = 0; right = 0; ready = true
    }
}

struct FlashcardsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var deck: [Word] = []
    @State private var i = 0
    @State private var open = false

    var body: some View {
        VStack(spacing: 18) {
            if i >= deck.count && !deck.isEmpty {
                Spacer()
                Image(systemName: "checkmark.seal.fill").font(.system(size: 56)).foregroundStyle(Palette.gold)
                Text("Колода пройдена").font(.title.weight(.bold))
                Button("К практике") { closeScreen(dismiss) }.buttonStyle(PrimaryButtonStyle())
                Spacer()
            } else if let w = deck[safe: i] {
                SessionTopBar(value: Double(i) / Double(deck.count), counter: "\(i + 1)/\(deck.count)") { closeScreen(dismiss) }
                Spacer(minLength: 0)
                VStack(spacing: 14) {
                    ArabicText(text: w.ar, size: 64)
                    SpeakButton(text: w.ar, size: 48)
                    if open {
                        Text(w.tr).font(.title3.italic()).foregroundStyle(Palette.accent)
                        Text(w.ru).font(.title2.weight(.semibold)).foregroundStyle(Palette.ink).multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 300)
                .glassCard(30, padding: 24)
                .rotation3DEffect(.degrees(open ? 0 : 0), axis: (0, 1, 0))
                .onTapGesture { withAnimation(.spring) { open = true } }
                Spacer(minLength: 0)
                if !open {
                    Button("Показать ответ") { withAnimation(.spring) { open = true } }.buttonStyle(PrimaryButtonStyle())
                } else {
                    GlassGroup(spacing: 8) {
                        HStack(spacing: 8) {
                            rate("Не помню", 1); rate("Трудно", 3); rate("Помню", 4, primary: true); rate("Легко", 5)
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(AppBackground())
        .toolbar(.hidden, for: .tabBar)
        .navigationBarBackButtonHidden(i < deck.count)
        .onAppear {
            guard deck.isEmpty else { return }
            let s = Store.shared.state
            var r = RNG()
            let due = s.srs.filter { $0.key.hasPrefix("W:") && $0.value.isDue }.compactMap { Catalog.shared.wordById[String($0.key.dropFirst(2))] }
            let fresh = Catalog.shared.words.filter { s.srs["W:" + $0.id] == nil }
            deck = Array((due + fresh.sampleR(max(0, 15 - due.count), &r)).prefix(15))
        }
    }
    private func rate(_ t: String, _ q: Int, primary: Bool = false) -> some View {
        Button {
            let w = deck[i]
            Store.shared.grade("W:" + w.id, q, label: "\(w.ar) — \(w.ru)")
            if q >= 3 { Store.shared.addXp(1) }
            Haptic.tap()
            withAnimation { open = false; i += 1 }
        } label: { Text(t).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7) }
        .buttonStyle(primary ? AnyButtonStyle(PrimaryButtonStyle()) : AnyButtonStyle(SecondaryButtonStyle()))
    }
}

struct AnyButtonStyle: ButtonStyle {
    private let make: (Configuration) -> AnyView
    init<S: ButtonStyle>(_ s: S) { make = { AnyView(s.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}

/// «Послушай и повтори»: запись остаётся только на телефоне и никуда не отправляется.
struct SpeakView: View {
    @State private var word: Word = Catalog.shared.words.filter { $0.pos != "phr" }.randomElement()!
    @State private var recorder: AVAudioRecorder?
    @State private var player: AVAudioPlayer?
    @State private var phase: Phase = .idle
    @State private var hasRecording = false
    enum Phase { case idle, recording, denied }

    private var url: URL { FileManager.default.temporaryDirectory.appendingPathComponent("dalia-speak.m4a") }

    var body: some View {
        Screen(title: "Послушай и повтори", large: false) {
            Text("1) прослушай образец · 2) запиши себя · 3) сравни · 4) повтори").font(.footnote).foregroundStyle(Palette.ink2)
            VStack(spacing: 10) {
                ArHint(ar: word.ar, tr: word.tr, size: 58)
                Text(word.ru).foregroundStyle(Palette.ink2)
                SpeakButton(text: word.ar, label: "Образец", size: 48)
            }
            .frame(maxWidth: .infinity)
            .glassCard(28, padding: 24)

            if phase == .denied {
                Notice(text: "Нет доступа к микрофону. Разрешите его: Настройки → Dália → Микрофон.", tone: .gold)
            }
            if phase == .recording {
                Button { stopRec() } label: { Label("Остановить запись", systemImage: "stop.fill") }
                    .buttonStyle(PrimaryButtonStyle())
            } else {
                Button { Task { await startRec() } } label: { Label(hasRecording ? "Записать заново" : "Записать себя", systemImage: "mic.fill") }
                    .buttonStyle(PrimaryButtonStyle())
            }
            if hasRecording && phase != .recording {
                HStack(spacing: 10) {
                    Button { playMine() } label: { Label("Моя запись", systemImage: "play.fill") }.buttonStyle(SecondaryButtonStyle())
                    Button { Speech.shared.speak(word.ar) } label: { Label("Образец", systemImage: "speaker.wave.2.fill") }.buttonStyle(SecondaryButtonStyle())
                }
            }
            Button("Другое слово →") {
                word = Catalog.shared.words.filter { $0.pos != "phr" }.randomElement()!
                hasRecording = false
            }
            .font(.headline).tint(Palette.accent).frame(maxWidth: .infinity)
            Text("Запись хранится только на телефоне и никуда не отправляется. Приложение не оценивает произношение автоматически: сравните сами, а правильность махраджей проверяйте у преподавателя.")
                .font(.caption).foregroundStyle(Palette.ink2)
        }
    }

    private func startRec() async {
        let ok = await AVAudioApplication.requestRecordPermission()
        guard ok else { phase = .denied; return }
        Speech.shared.stop()
        AudioSessionManager.forRecording()
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
                                       AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue]
        recorder = try? AVAudioRecorder(url: url, settings: settings)
        recorder?.record(forDuration: 8)
        phase = .recording
        DispatchQueue.main.asyncAfter(deadline: .now() + 8.1) { if phase == .recording { stopRec() } }
    }
    private func stopRec() {
        recorder?.stop()
        phase = .idle
        hasRecording = FileManager.default.fileExists(atPath: url.path)
        AudioSessionManager.activate()
    }
    private func playMine() {
        AudioSessionManager.activate()
        player = try? AVAudioPlayer(contentsOf: url)
        player?.play()
    }
}

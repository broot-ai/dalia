import SwiftUI

/// Одно упражнение: выбор ответа или сборка слова. После проверки — объяснение и правильный ответ.
struct ExerciseView: View {
    let ex: Exercise
    var onAnswer: (Bool) -> Void
    var onNext: () -> Void

    @State private var sel: Int?
    @State private var seq: [Int] = []
    @State private var result: Bool?

    var built: String {
        if case let .build(_, _, tiles) = ex.body { return seq.map { tiles[$0] }.joined() }
        return ""
    }
    var canCheck: Bool {
        switch ex.body {
        case .choice: return sel != nil
        case .build: return !seq.isEmpty
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            RichText(ex.prompt).font(.title3.weight(.semibold)).foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)

            switch ex.body {
            case let .choice(stem, options, answer):
                if let stem, stem.ar != nil || stem.text != nil || stem.audio != nil {
                    VStack(spacing: 8) {
                        if let ar = stem.ar {
                            ArabicText(text: ar, size: ar.count > 40 ? 26 : ar.count > 14 ? 38 : 64, quran: ar.count > 40)
                        }
                        if let sub = stem.sub { Text(sub).font(.subheadline.italic()).foregroundStyle(Palette.accent) }
                        if let t = stem.text { Text(t).font(.title3) }
                        if let a = stem.audio { SpeakButton(text: a, label: stem.audioOnly ? "Слушать" : nil, size: stem.audioOnly ? 52 : 40) }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .glassCard(24)
                }
                let oneCol = options.contains { $0.label.count > 22 }
                LazyVGrid(columns: oneCol ? [GridItem(.flexible())] : [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(Array(options.enumerated()), id: \.offset) { i, o in
                        OptionButton(option: o, state: optionState(i, answer)) {
                            guard result == nil else { return }
                            Haptic.tap()
                            sel = i
                        }
                        .accessibilityIdentifier("option-\(i)")
                    }
                }
            case let .build(_, hint, tiles):
                if let hint { Text(hint).font(.subheadline).foregroundStyle(Palette.ink2).frame(maxWidth: .infinity) }
                ArabicText(text: built.isEmpty ? " " : built, size: 44)
                    .frame(maxWidth: .infinity, minHeight: 80)
                    .glassCard(22)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(Array(tiles.enumerated()), id: \.offset) { i, t in
                        Button {
                            guard result == nil, !seq.contains(i) else { return }
                            Haptic.tap(); seq.append(i)
                        } label: {
                            ArabicText(text: t, size: 30, color: seq.contains(i) ? Palette.ink2.opacity(0.35) : Palette.ink)
                                .frame(maxWidth: .infinity, minHeight: 58)
                                .glassCard(16, interactive: true, padding: 0)
                        }
                        .buttonStyle(.plain)
                        .disabled(seq.contains(i) || result != nil)
                    }
                }
                .environment(\.layoutDirection, .rightToLeft)
                HStack {
                    Button { seq.removeLast() } label: { Label("Убрать", systemImage: "delete.left") }
                        .disabled(seq.isEmpty || result != nil)
                    Spacer()
                    Button("Очистить") { seq.removeAll() }.disabled(seq.isEmpty || result != nil)
                }
                .font(.subheadline).tint(Palette.accent)
            }

            if let result {
                feedback(result)
            } else {
                Button("Проверить") { check() }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("check-button")
                    .disabled(!canCheck)
                    .opacity(canCheck ? 1 : 0.5)
                    .padding(.top, 4)
            }
        }
        .onAppear {
            if let s = ex.stem, s.audioOnly, let a = s.audio {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { Speech.shared.speak(a) }
            }
        }
    }

    private func optionState(_ i: Int, _ answer: Int) -> OptionButton.State {
        guard let result else { return sel == i ? .selected : .idle }
        if i == answer { return .correct }
        if sel == i && !result { return .wrong }
        return .dim
    }

    private func check() {
        guard result == nil, canCheck else { return }
        let ok: Bool
        switch ex.body {
        case let .choice(_, _, answer): ok = sel == answer
        case let .build(target, _, _): ok = built == target
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { result = ok }
        ok ? Haptic.success() : Haptic.error()
        onAnswer(ok)
    }

    @ViewBuilder private func feedback(_ ok: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.title2).foregroundStyle(ok ? Palette.accent : Palette.wrong)
                Text(ok ? "Верно!" : "Не совсем").font(.title3.weight(.bold)).foregroundStyle(Palette.ink)
                Spacer()
                if let a = ex.audio { SpeakButton(text: a, size: 36) }
            }
            if !ok {
                switch ex.body {
                case let .choice(_, options, answer):
                    if let sel { answerLine("Ваш ответ:", options[sel]) }
                    answerLine("Правильный ответ:", options[answer])
                case let .build(target, _, _):
                    HStack { Text("Правильно:").font(.subheadline); ArabicText(text: target, size: 26) }
                }
            }
            RichText(ex.explain + (ok ? "" : " Мы вернёмся к этому в повторении."))
                .font(.subheadline).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
            Button("Дальше") { onNext() }.buttonStyle(PrimaryButtonStyle()).accessibilityIdentifier("next-button")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(ok ? "feedback-ok" : "feedback-wrong")
        .glassCard(22, tint: ok ? Palette.mint.opacity(0.35) : Palette.wrongSoft)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func answerLine(_ t: String, _ o: Option) -> some View {
        HStack(spacing: 6) {
            Text(t).font(.subheadline).foregroundStyle(Palette.ink2)
            if o.ar { ArabicText(text: o.label, size: 24) } else { RichText(o.label).font(.subheadline.weight(.semibold)) }
        }
    }
}

struct OptionButton: View {
    enum State { case idle, selected, correct, wrong, dim }
    var option: Option
    var state: State
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                if option.ar { ArabicText(text: option.label, size: 32, color: fg) }
                else { RichText(option.label).font(.body.weight(.semibold)).foregroundStyle(fg).multilineTextAlignment(.center) }
                if let sub = option.sub { Text(sub).font(.caption).foregroundStyle(Palette.ink2) }
            }
            .frame(maxWidth: .infinity, minHeight: option.ar ? 72 : 56)
            .padding(.horizontal, 10)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(bg))
            .glassCard(18, tint: tint, interactive: state == .idle || state == .selected, padding: 0)
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(border, lineWidth: state == .idle || state == .dim ? 0 : 2))
            .opacity(state == .dim ? 0.55 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(state == .selected ? .isSelected : [])
    }
    var fg: Color { state == .wrong ? Palette.wrong : Palette.ink }
    var bg: Color {
        switch state {
        case .selected: return Palette.mintSoft.opacity(0.6)
        case .correct: return Palette.mint.opacity(0.45)
        case .wrong: return Palette.wrongSoft
        default: return .clear
        }
    }
    var tint: Color? { state == .correct ? Palette.mint.opacity(0.5) : state == .selected ? Palette.mint.opacity(0.3) : nil }
    var border: Color {
        switch state {
        case .selected: return Palette.green
        case .correct: return Palette.green
        case .wrong: return Palette.wrong
        default: return .clear
        }
    }
}

/// Шапка урока: закрыть, прогресс, счётчик.
struct SessionTopBar: View {
    var value: Double
    var counter: String
    var onClose: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            GlassIconButton(icon: "xmark", size: 36, action: onClose)
                .accessibilityLabel("Закрыть")
                .accessibilityIdentifier("close-session")
            ProgressBar(value: value, height: 10)
            Text(counter).font(.footnote.monospacedDigit()).foregroundStyle(Palette.ink2)
        }
    }
}

/// Последовательность упражнений с повтором ошибок и итогом (курсы, Коран, повторение).
struct QuizRunner: View {
    var make: () -> [Exercise]
    var lessonId: String?
    var title: String?
    var xpPerRight = 2
    var completeXp = 10
    var onExit: () -> Void

    @State private var base: [Exercise] = []
    @State private var queue: [(ex: Exercise, retry: Bool)] = []
    @State private var i = 0
    @State private var right = 0
    @State private var started = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if queue.isEmpty && started {
                Notice(text: "Здесь пока нет заданий.")
            } else if i >= queue.count && started {
                let score = base.isEmpty ? 100 : Int((Double(right) / Double(base.count) * 100).rounded())
                VStack(spacing: 12) {
                    Image(systemName: score >= 80 ? "star.circle.fill" : "leaf.circle.fill").font(.system(size: 56)).foregroundStyle(score >= 80 ? Palette.gold : Palette.mint)
                    Text("Проверка завершена").font(.title2.weight(.bold))
                    Text("С первой попытки: \(right) из \(base.count) (\(score)%)").foregroundStyle(Palette.ink2)
                    if score < 70 { Notice(text: "Перечитайте объяснение и попробуйте ещё раз — ошибки уже добавлены в повторение.", tone: .gold) }
                    Button("Готово", action: onExit).buttonStyle(PrimaryButtonStyle())
                    Button("Ещё раз") { reset() }.buttonStyle(SecondaryButtonStyle())
                }
                .frame(maxWidth: .infinity)
                .glassCard(26, padding: 20)
            } else if i < queue.count {
                HStack(spacing: 10) {
                    ProgressBar(value: Double(i) / Double(max(1, queue.count)), height: 10)
                    Text("\(i + 1)/\(queue.count)").font(.footnote.monospacedDigit()).foregroundStyle(Palette.ink2)
                }
                if let title { Text(title).font(.caption).foregroundStyle(Palette.ink2) }
                if queue[i].retry { Chip(text: "Повтор ошибки", icon: "arrow.uturn.backward", tone: .gold) }
                let cur = queue[i]
                ExerciseView(ex: cur.ex, onAnswer: { ok in
                    if !cur.retry && ok { right += 1; Store.shared.addXp(xpPerRight) }
                    if let k = cur.ex.srsKey { Store.shared.grade(k, ok ? 4 : 1, label: cur.ex.label, lessonId: lessonId) }
                    if !ok && !cur.retry { queue.append((cur.ex, true)) }
                }, onNext: {
                    if i + 1 >= queue.count, let lessonId {
                        Store.shared.completeLesson(lessonId, score: Int((Double(right) / Double(max(1, base.count)) * 100).rounded()))
                        Store.shared.addXp(completeXp)
                    }
                    withAnimation { i += 1 }
                })
                .id(cur.ex.id.uuidString + "\(i)")
            }
        }
        .onAppear { if !started { reset() } }
    }

    private func reset() {
        base = make()
        queue = base.map { ($0, false) }
        i = 0; right = 0; started = true
    }
}

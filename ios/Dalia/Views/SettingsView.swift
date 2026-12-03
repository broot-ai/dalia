import SwiftUI
import UniformTypeIdentifiers

/// Настройки внутри приложения. Те же основные настройки есть в «Настройки iOS → Dália»,
/// изменения там подхватываются при возвращении в приложение.
struct SettingsView: View {
    @State private var name = Store.shared.state.name
    @State private var exporting = false
    @State private var importing = false
    @State private var confirmReset = false
    @State private var msg: String?
    @Environment(\.openURL) private var openURL

    var body: some View {
        let st = Store.shared.state.settings
        Form {
            Section("Профиль") {
                TextField("Как к вам обращаться (необязательно)", text: $name)
                    .onSubmit { Store.shared.setName(name) }
                    .onChange(of: name) { _, v in Store.shared.setName(v) }
                NavigationLink(value: Route.account) { Label(Cloud.shared.signedIn ? "Аккаунт: \(Cloud.shared.account)" : "Войти через Telegram", systemImage: "paperplane") }
            }

            Section {
                Picker("Подсказка чтения", selection: bind(\.translit)) {
                    Text("Русскими буквами").tag("ru"); Text("Латиницей").tag("lat"); Text("Скрыть").tag("none")
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack { Text("Размер арабского"); Spacer(); Text("\(Int(st.arScale * 100))%").foregroundStyle(Palette.ink2) }
                    Slider(value: bind(\.arScale), in: 0.8...1.6, step: 0.05).tint(Palette.green)
                    ArabicText(text: "بِسْمِ اللَّهِ", size: 28).frame(maxWidth: .infinity)
                }
                Toggle("Перевод аятов", isOn: bind(\.showTranslation)).tint(Palette.green)
                Picker("Тема", selection: bind(\.theme)) {
                    Text("Как в системе").tag("system"); Text("Светлая").tag("light"); Text("Тёмная").tag("dark")
                }
            } header: { Text("Чтение") }

            Section {
                Stepper("Цель дня: \(st.dailyGoal) XP", value: bind(\.dailyGoal), in: 10...200, step: 10)
            } header: { Text("Цель") } footer: { Text("Урок даёт 10 XP и ещё по 2 за каждый верный ответ.") }

            Section {
                VStack(alignment: .leading, spacing: 6) {
                    HStack { Text("Скорость озвучки"); Spacer(); Text(String(format: "%.0f%%", st.rate * 100)).foregroundStyle(Palette.ink2) }
                    Slider(value: bind(\.rate), in: 0.5...1.2, step: 0.05).tint(Palette.green)
                }
                Button { Speech.shared.speak("السَّلَامُ عَلَيْكُمْ") } label: { Label("Проверить голос", systemImage: "speaker.wave.2") }
                if !Speech.shared.hasArabicVoice {
                    Text("Арабский голос не найден. Добавьте его: Настройки → Универсальный доступ → Устный контент → Голоса → Арабский.").font(.footnote)
                }
            } header: { Text("Озвучка") } footer: { Text("Для уроков — синтез речи iPhone. Для Корана — только записи чтецов.") }

            Section("Коран") {
                Picker("Чтец", selection: bind(\.reciter)) {
                    ForEach(Catalog.shared.reciters) { Text($0.ru).tag($0.id) }
                }
                Button {
                    Recitation.shared.play(reciter: st.reciter, sura: 112, .init(from: 1, rate: st.quranRate))
                } label: { Label("Образец: сура 112", systemImage: "play.circle") }
                Picker("Скорость чтеца", selection: bind(\.quranRate)) {
                    ForEach([0.75, 0.9, 1.0, 1.25, 1.5], id: \.self) { Text(String(format: "%g×", $0)).tag($0) }
                }
                Toggle("После суры — следующая", isOn: bind(\.autoNext)).tint(Palette.green)
            }

            Section("iPhone") {
                NavigationLink(value: Route.reminders) { Label("Напоминания и Dynamic Island", systemImage: "bell.badge") }
                NavigationLink(value: Route.iconPicker) { Label("Оформление: тема и иконка", systemImage: "paintpalette") }
                Toggle(isOn: Binding(get: { Prefs.haptics }, set: { Prefs.haptics = $0 })) { Label("Тактильный отклик", systemImage: "hand.tap") }.tint(Palette.green)
                Button { openURL(URL(string: UIApplication.openSettingsURLString)!) } label: { Label("Открыть «Настройки iOS → Dália»", systemImage: "gear") }
            }

            Section {
                Button { exporting = true } label: { Label("Сохранить резервную копию", systemImage: "square.and.arrow.up") }
                Button { importing = true } label: { Label("Восстановить из файла", systemImage: "square.and.arrow.down") }
                if let msg { Text(msg).font(.footnote).foregroundStyle(Palette.accent) }
            } header: { Text("Резервная копия") } footer: { Text("Файл совместим с сайтом Dália: копию можно перенести в обе стороны.") }

            Section {
                Button("Сбросить весь прогресс", role: .destructive) { confirmReset = true }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .navigationTitle("Настройки")
        .navigationBarTitleDisplayMode(.inline)
        .fileExporter(isPresented: $exporting, document: BackupDoc(data: Store.shared.exportData()), contentType: .json,
                      defaultFilename: "dalia-backup-\(AppState.dayKey()).json") { r in
            if case .success = r { msg = "Резервная копия сохранена." }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { r in
            guard case let .success(url) = r else { return }
            let ok = url.startAccessingSecurityScopedResource()
            defer { if ok { url.stopAccessingSecurityScopedResource() } }
            if let d = try? Data(contentsOf: url) { msg = Store.shared.importData(d) ?? "Прогресс восстановлен." }
        }
        .confirmationDialog("Сбросить весь прогресс?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Сбросить", role: .destructive) { Store.shared.resetAll(); msg = "Прогресс сброшен." }
        } message: { Text("Уроки, повторение, XP и закладки на этом телефоне будут удалены. Сначала можно сохранить резервную копию.") }
    }

    private func bind<T>(_ kp: WritableKeyPath<Settings, T>) -> Binding<T> {
        Binding(get: { Store.shared.state.settings[keyPath: kp] }, set: { v in Store.shared.setSettings { $0[keyPath: kp] = v } })
    }
}

struct BackupDoc: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

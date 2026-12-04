import XCTest

/// Проверка интерфейса в симуляторе: нажатия, урок, озвучка, чтец Корана.
/// Снимки экранов сохраняются в папку из переменной SHOTS_DIR (её передаёт сборка на GitHub).
final class DaliaUITests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    private func launch(_ route: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotRoute", route, "-demo", "YES"]
        app.launch()
        return app
    }
    private func shot(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        if let dir = ProcessInfo.processInfo.environment["SHOTS_DIR"] {
            try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("ui-\(name).png"))
        }
        let a = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    /// Упражнение: выбрать ответ → «Проверить» → объяснение → «Дальше» → следующий шаг.
    func testLessonExercise() {
        let app = launch("lesson-ex")
        let option = app.buttons["option-0"]
        // Упражнение выбирается случайно: если выпала сборка слова (без вариантов), проверяем только наличие «Проверить»
        if !option.waitForExistence(timeout: 10) {
            XCTAssertTrue(app.buttons["check-button"].exists, "на экране упражнение")
            shot("lesson-build")
            return
        }
        let check = app.buttons["check-button"]
        XCTAssertTrue(check.exists)
        XCTAssertFalse(check.isEnabled, "«Проверить» неактивна, пока ответ не выбран")
        option.tap()
        XCTAssertTrue(check.isEnabled, "после выбора «Проверить» активна")
        check.tap()
        let next = app.buttons["next-button"]
        XCTAssertTrue(next.waitForExistence(timeout: 5), "после проверки — объяснение и «Дальше»")
        let fb = app.otherElements.matching(NSPredicate(format: "identifier BEGINSWITH 'feedback-'")).firstMatch
        shot("lesson-feedback")
        XCTAssertTrue(fb.exists || app.staticTexts["Верно!"].exists || app.staticTexts["Не совсем"].exists, "видна оценка ответа")
        next.tap()
        sleep(1)
        shot("lesson-next-step")
    }

    /// Чтец Корана: одно нажатие «Слушать суру» → запись загружается и играет.
    func testRecitationPlaysOnFirstTap() {
        let app = launch("sura")
        let play = app.buttons["play-sura"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        play.tap()
        let status = app.descendants(matching: .any)["player-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10), "после первого нажатия появилось состояние плеера")
        let playing = NSPredicate(format: "value == 'playing'")
        let exp = expectation(for: playing, evaluatedWith: status)
        let r = XCTWaiter.wait(for: [exp], timeout: 25)
        shot("sura-playing")
        XCTAssertEqual(r, .completed, "запись чтеца заиграла с первого нажатия (сеть есть)")
        // Пауза тем же нажатием
        play.tap()
        sleep(1)
        XCTAssertEqual(status.value as? String, "paused", "пауза с одного нажатия")
        shot("sura-paused")
        // Аудит: на экране этой суры мини-плеер не дублирует панель чтеца…
        XCTAssertFalse(app.buttons["Закрыть плеер"].exists, "мини-плеер скрыт на экране той же суры")
        // …а после возврата назад он появляется
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Закрыть плеер"].waitForExistence(timeout: 5), "назад работает, мини-плеер виден на списке")
        shot("quran-miniplayer")
    }

    /// Аудит: «Учёба» — справочник открывается, «назад» возвращает, уроки на месте.
    func testLearnNavigation() {
        let app = launch("learn")
                XCTAssertTrue(tapAny(app, "28 букв"), "плитка «Алфавит»")
        XCTAssertTrue(app.navigationBars["Алфавит"].waitForExistence(timeout: 5), "открылся алфавит")
        shot("alphabet")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Учёба"].waitForExistence(timeout: 5), "назад на «Учёбу»")
        // Уровень «Словарный запас» по-прежнему ведёт в словарь
        for _ in 0..<4 { app.swipeDown() }
        XCTAssertTrue(tapAny(app, "Словарный запас"), "уровень «Словарный запас»")
        XCTAssertTrue(app.navigationBars["Словарь"].waitForExistence(timeout: 5), "уровень 4 открывает словарь")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        // Уроки чтения доступны
        let lesson = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Буквы'")).firstMatch
        for _ in 0..<8 where !lesson.exists { app.swipeUp() }
        XCTAssertTrue(lesson.exists, "уроки чтения на месте")
        shot("learn-lessons")
    }

    /// Аудит: озвучка буквы на месте, профиль и настройки открываются.
    func testLetterSpeechAndProfile() {
        let app = launch("letter")
        let speak = app.buttons["Слушать"].firstMatch
        XCTAssertTrue(speak.waitForExistence(timeout: 10), "кнопка озвучки буквы")
        speak.tap()
        shot("letter")
        let p = launch("profile")
        let settings = p.buttons.matching(NSPredicate(format: "label CONTAINS 'Настройки, напоминания'")).firstMatch
        for _ in 0..<8 where !settings.exists { p.swipeUp() }
        XCTAssertTrue(settings.exists, "вход в настройки")
        shot("profile-bottom")
        settings.tap()
        XCTAssertTrue(p.navigationBars["Настройки"].waitForExistence(timeout: 5))
        let rem = p.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Напоминания'")).firstMatch
        for _ in 0..<6 where !rem.exists { p.swipeUp() }
        XCTAssertTrue(rem.exists, "напоминания доступны в настройках")
        let icon = p.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Оформление'")).firstMatch
        XCTAssertTrue(icon.exists, "оформление (тема и иконка) доступно в настройках")
        shot("settings")
    }

    /// Все вкладки открываются.
    func testTabs() {
        let app = launch("home")
        for t in ["Учёба", "Практика", "Коран", "Профиль", "Главная"] {
            let b = app.tabBars.buttons[t]
            XCTAssertTrue(b.waitForExistence(timeout: 5), "вкладка \(t)")
            b.tap()
            sleep(1)
        }
        shot("tabs-home")
    }

    /// Вход: кнопка Telegram на экране аккаунта по центру и нажимается.
    func testLoginButtonCentered() {
        let app = launch("account")
        let b = app.buttons["Войти через Telegram"]
        XCTAssertTrue(b.waitForExistence(timeout: 10))
        let screenMid = app.windows.firstMatch.frame.midX
        XCTAssertEqual(b.frame.midX, screenMid, accuracy: 3, "кнопка Telegram по центру")
        shot("account")
    }

    // MARK: - Кнопки по всем разделам

    private func tapAny(_ app: XCUIApplication, _ label: String, _ swipes: Int = 6) -> Bool {
        let el = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
        var n = 0
        while !(el.exists && el.isHittable) && n < swipes { app.swipeUp(); n += 1 }
        guard el.exists else { return false }
        // Не нажимать сквозь плавающую панель вкладок внизу
        if el.frame.maxY > app.frame.height - 120 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
            sleep(1)
        }
        el.tap(); return true
    }
    private func back(_ app: XCUIApplication) {
        let b = app.navigationBars.buttons.element(boundBy: 0)
        if b.waitForExistence(timeout: 3) { b.tap() }
        sleep(1)
    }
    private func expectNav(_ app: XCUIApplication, _ title: String, _ what: String) {
        XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 6), what)
    }

    func testButtonsHome() {
        let app = launch("home")
        XCTAssertTrue(tapAny(app, "Продолжить"), "кнопка «Продолжить»")
        XCTAssertTrue(app.buttons["xmark"].waitForExistence(timeout: 6) || app.buttons["Закрыть"].exists || app.otherElements["option-0"].exists || app.buttons["Дальше"].exists, "открылся урок")
        shot("btn-home-lesson")
        let close = app.buttons["close-session"]
        XCTAssertTrue(close.waitForExistence(timeout: 4), "кнопка «Закрыть» в уроке")
        close.tap()
        sleep(1)
        shot("btn-home-after-close")
        XCTAssertFalse(app.buttons["close-session"].exists, "урок закрылся по крестику")
        XCTAssertTrue(app.buttons["word-of-day"].waitForExistence(timeout: 4) || tapAny(app, "Слово дня"), "карточка «Слово дня»")
        if app.buttons["word-of-day"].exists { _ = tapAny(app, "Слово дня") }
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'избранное' OR label CONTAINS 'избранном'")).firstMatch.waitForExistence(timeout: 6), "открылась страница слова")
        shot("btn-word")
        back(app)
        XCTAssertTrue(tapAny(app, "Все уроки"), "ссылка «Все уроки»")
        expectNav(app, "Учёба", "«Все уроки» открывает «Учёбу»")
    }

    func testButtonsLearn() {
        let app = launch("learn")
        for (tile, title) in [("28 букв", "Алфавит"), ("огласовки и артикль", "Правила чтения"), ("где рождается звук", "Махрадж"), ("уроков · примеры из аятов", "Таджвид")] {
            XCTAssertTrue(tapAny(app, tile), "плитка «\(title)»")
            expectNav(app, title, "открылся «\(title)»")
            back(app)
            app.swipeDown(); app.swipeDown(); app.swipeDown()
        }
        XCTAssertTrue(tapAny(app, "Грамматика"), "уровень «Грамматика»")
        expectNav(app, "Грамматика", "уровень 5 открывает грамматику")
        shot("btn-grammar")
    }

    func testButtonsMakhraj() {
        let app = launch("makharij")
        XCTAssertTrue(tapAny(app, "Анфас"), "переключатель «Анфас»")
        XCTAssertTrue(tapAny(app, "Язык"), "подпись «Язык» на схеме")
        XCTAssertTrue(app.staticTexts["Язык"].waitForExistence(timeout: 4), "карточка зоны «Язык»")
        XCTAssertTrue(tapAny(app, "Подробнее"), "«Подробнее»")
        XCTAssertTrue(app.buttons["Готово"].waitForExistence(timeout: 5), "открылось «Подробнее»")
        shot("btn-makhraj-more")
        app.buttons["Готово"].tap()
        XCTAssertTrue(tapAny(app, "Карусель"), "вид «Карусель»")
        expectNav(app, "Карусель (слайдер)", "открылась карусель")
        shot("btn-makhraj-carousel")
    }

    func testButtonsQuranJuz() {
        let app = launch("quran")
        let all = app.buttons["Суры"]
        XCTAssertTrue(all.waitForExistence(timeout: 8)); all.tap()
        let j = app.buttons["Джуз 2"]
        XCTAssertTrue(j.waitForExistence(timeout: 5), "лента джузов")
        j.tap()
        XCTAssertTrue(tapAny(app, "Джуз 2 целиком"), "переход к джузу")
        expectNav(app, "Джуз 2", "открылся джуз 2")
        let play = app.buttons["play-juz"]
        XCTAssertTrue(play.waitForExistence(timeout: 5)); play.tap()
        let pause = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Пауза'")).firstMatch
        XCTAssertTrue(pause.waitForExistence(timeout: 25), "джуз заиграл с первого нажатия")
        shot("btn-juz-playing")
        app.buttons["Остановить"].firstMatch.tap()
        XCTAssertTrue(tapAny(app, "Аль-Бакара"), "сура из состава джуза")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Джуз 2'")).firstMatch.waitForExistence(timeout: 8), "метка начала джуза в суре")
        shot("btn-juz-sura")
    }

    func testJuzTab() {
        let app = launch("quran")
        XCTAssertTrue(tapAny(app, "Джузы", 0), "вкладка «Джузы»")
        let j15 = app.buttons["juz-row-15"]
        for _ in 0..<8 where !(j15.exists && j15.isHittable) { app.swipeUp() }
        XCTAssertTrue(j15.exists, "джуз 15 в списке")
        shot("btn-juz-list")
        _ = tapAny(app, "Джуз 15", 0)
        expectNav(app, "Джуз 15", "открылся джуз 15")
    }

    func testButtonsPracticeProfile() {
        let app = launch("practice")
        XCTAssertTrue(tapAny(app, "изученные буквы"), "режим «Буквы»")
        sleep(2)
        shot("btn-practice-letters")
        XCTAssertTrue(app.buttons["option-0"].waitForExistence(timeout: 6) || app.buttons["check-button"].exists, "повторение открылось")
        XCTAssertTrue(app.buttons["close-session"].exists, "крестик в повторении")
        app.buttons["close-session"].tap()
        sleep(1)
        XCTAssertTrue(tapAny(app, "Карточки"), "«Карточки»")
        XCTAssertTrue(app.buttons["Показать ответ"].waitForExistence(timeout: 6), "карточки открылись")
        app.buttons["Показать ответ"].tap()
        XCTAssertTrue(app.buttons["Помню"].waitForExistence(timeout: 3), "оценка карточки")
        app.buttons["Помню"].tap()
        let p = launch("profile")
        XCTAssertTrue(tapAny(p, "Настройки, напоминания"), "вход в настройки")
        expectNav(p, "Настройки", "настройки открылись")
        XCTAssertTrue(tapAny(p, "Оформление"), "«Оформление»")
        expectNav(p, "Оформление", "оформление открылось")
        XCTAssertTrue(tapAny(p, "Тема Песок", 2), "выбор темы")
        shot("btn-theme-sand")
        _ = tapAny(p, "Тема Изумруд", 2)
    }
}

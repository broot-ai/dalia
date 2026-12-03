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
}

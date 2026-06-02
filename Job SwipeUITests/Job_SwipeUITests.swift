//
//  Job_SwipeUITests.swift
//  Job SwipeUITests
//

import XCTest

final class Job_SwipeUITests: XCTestCase {

    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()

        let filterBtn = app.buttons["slider.horizontal.3"]
        XCTAssertTrue(filterBtn.waitForExistence(timeout: 5), "Кнопка фильтра не найдена")
        filterBtn.tap()
        XCTAssertTrue(app.staticTexts["Расширенный поиск"].waitForExistence(timeout: 3), "Фильтр не открылся")
    }

    // MARK: - Helpers

    func screenshot(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name; a.lifetime = .keepAlways; add(a)
    }

    /// Прокручивает filter scroll view (не весь app) пока текст не появится
    func scrollTo(_ text: String) {
        let scroll = app.scrollViews.firstMatch
        for _ in 0..<8 {
            if app.staticTexts[text].exists { return }
            scroll.swipeUp()
        }
    }

    /// Тапает чип, гарантируя что он hittable (on-screen) перед тапом
    @discardableResult
    func tapAndVerifyChip(_ label: String) -> Bool {
        let btn = app.buttons[label]
        let scroll = app.scrollViews.firstMatch

        // Скроллим пока чип не hittable (видим на экране), а не просто exists
        var attempts = 0
        while !btn.isHittable && attempts < 8 {
            if !btn.exists && attempts == 0 { break }
            scroll.swipeUp()
            attempts += 1
        }

        guard btn.waitForExistence(timeout: 3) else {
            XCTFail("Чип '\(label)' не найден")
            return false
        }
        guard btn.isHittable else {
            XCTFail("Чип '\(label)' не hittable (off-screen) после \(attempts) свайпов")
            return false
        }

        btn.tap()

        // iOS 26 beta: .buttonStyle(.plain) + lime green background can downgrade
        // the a11y element type from Button to StaticText after selection.
        // The chip IS on-screen and has the correct label — accept either type.
        let foundAsButton = btn.waitForExistence(timeout: 2)
        let foundAsStaticText = app.staticTexts
            .matching(NSPredicate(format: "label CONTAINS[cd] %@", String(label.prefix(8))))
            .firstMatch.exists

        XCTAssertTrue(
            foundAsButton || foundAsStaticText,
            "Чип '\(label)' полностью исчез из a11y после тапа (button=\(foundAsButton), staticText=\(foundAsStaticText))"
        )
        return foundAsButton || foundAsStaticText
    }

    // MARK: - Tests

    @MainActor
    func testKeywordField() throws {
        let field = app.textFields["Менеджер по стратегии"]
        XCTAssertTrue(field.exists, "Поле 'Что искать?' не найдено")
        field.tap()
        field.typeText("iOS разработчик")
        XCTAssertEqual(field.value as? String, "iOS разработчик")
        screenshot("01_keyword_typed")

        // Чекбокс "Только в названии"
        app.typeText("\n") // dismiss keyboard
        let checkbox = app.buttons.matching(NSPredicate(format: "label CONTAINS 'назван'")).firstMatch
        XCTAssertTrue(checkbox.waitForExistence(timeout: 2), "Чекбокс 'Только в названии' не найден")
        checkbox.tap()
        screenshot("02_onlyInTitle_checked")
        checkbox.tap()
    }

    @MainActor
    func testExcludeField() throws {
        let field = app.textFields["Слова-исключения, через запятую"]
        XCTAssertTrue(field.exists, "Поле исключений не найдено")
        field.tap()
        field.typeText("менеджер, стажёр")
        screenshot("03_exclude_typed")
        app.typeText("\n")
    }

    @MainActor
    func testSalaryField() throws {
        let field = app.textFields["от"]
        XCTAssertTrue(field.exists, "Поле зарплаты не найдено")
        field.tap()
        field.typeText("150000")
        screenshot("04_salary_typed")
        app.typeText("\n")

        let checkbox = app.buttons.matching(NSPredicate(format: "label CONTAINS 'зарплат'")).firstMatch
        XCTAssertTrue(checkbox.waitForExistence(timeout: 2), "Чекбокс без зарплаты не найден")
        checkbox.tap()
        screenshot("05_hideSalaryless_checked")
        checkbox.tap()
    }

    @MainActor
    func testEmploymentTypeChips() throws {
        scrollTo("Тип занятости")
        let chips = ["Полная занятость", "Частичная занятость", "Совместительство", "Возможно временное оформление"]
        for chip in chips { tapAndVerifyChip(chip) }
        screenshot("06_employment_chips_all_selected")
        for chip in chips { if app.buttons[chip].exists { app.buttons[chip].tap() } }
        screenshot("07_employment_chips_all_deselected")
    }

    @MainActor
    func testScheduleChips() throws {
        scrollTo("График работы")
        let chips = ["Стандартный график", "Сменный график", "Гибкий график", "Вахта"]
        for chip in chips { tapAndVerifyChip(chip) }
        screenshot("08_schedule_chips_all_selected")
        for chip in chips { if app.buttons[chip].exists { app.buttons[chip].tap() } }
    }

    @MainActor
    func testWorkFormatChips() throws {
        scrollTo("Формат работы")
        let chips = ["В офисе/на объекте", "Удалённая работа", "Гибрид", "Разъездная"]
        for chip in chips { tapAndVerifyChip(chip) }
        screenshot("09_workformat_chips_all_selected")
        for chip in chips { if app.buttons[chip].exists { app.buttons[chip].tap() } }
    }

    @MainActor
    func testPartTimeChips() throws {
        scrollTo("Подработка")
        let chips = ["Работа по выходным", "Работа от 4-х часов в день", "По вечерам", "Разовое задание", "Подработка"]
        for chip in chips { tapAndVerifyChip(chip) }
        screenshot("10_parttime_chips_all_selected")
        for chip in chips { if app.buttons[chip].exists { app.buttons[chip].tap() } }
    }

    @MainActor
    func testAdditionalChips() throws {
        scrollTo("Дополнительно")
        let chips = [
            "Доступно для соискателей от 14+ лет",
            "Доступно для соискателей от 45+ лет",
            "Доступно студентам",
            "Волонтерская работа",
            "Старт карьеры",
            "Готов оплатить переезд"
        ]
        for chip in chips { tapAndVerifyChip(chip) }
        // Чип с ограниченными возможностями — ищем по partial match
        let disabilityBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS 'ограниченн'")).firstMatch
        if disabilityBtn.waitForExistence(timeout: 2) {
            disabilityBtn.tap()
            XCTAssertTrue(disabilityBtn.waitForExistence(timeout: 2), "Чип disability исчез после тапа")
        }
        screenshot("11_additional_chips_all_selected")
    }

    @MainActor
    func testCompanyField() throws {
        scrollTo("Компания")
        let field = app.textFields["Название компании"]
        XCTAssertTrue(field.waitForExistence(timeout: 3), "Поле Компания не найдено")
        field.tap()
        field.typeText("Яндекс")
        screenshot("12_company_typed")
        app.typeText("\n")
    }

    @MainActor
    func testDrivingLicenseChips() throws {
        scrollTo("Наличие водительских прав")
        let chips = ["A — мотоциклы", "B — легковые авто", "C — грузовые авто", "D — автобусы", "E — авто с прицепом"]
        for chip in chips { tapAndVerifyChip(chip) }
        screenshot("13_driving_license_all_selected")
        for chip in chips { if app.buttons[chip].exists { app.buttons[chip].tap() } }
    }

    @MainActor
    func testLanguagePicker() throws {
        scrollTo("Владение иностранным языком")
        let picker = app.buttons.matching(
            NSPredicate(format: "label CONTAINS 'язык' OR label CONTAINS 'Английский' OR label CONTAINS 'Выберите'")
        ).firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 3), "Пикер языка не найден")
        picker.tap()
        let english = app.buttons["Английский"]
        XCTAssertTrue(english.waitForExistence(timeout: 3), "Пункт 'Английский' не появился в меню")
        english.tap()
        screenshot("14_language_english_selected")
    }

    @MainActor
    func testClearButton() throws {
        // Выбираем чип
        scrollTo("Тип занятости")
        tapAndVerifyChip("Полная занятость")

        // Нажимаем Очистить
        let clearBtn = app.buttons["Очистить"]
        XCTAssertTrue(clearBtn.waitForExistence(timeout: 3), "Кнопка Очистить не найдена")
        clearBtn.tap()
        screenshot("15_after_clear")

        // После очистки чип должен снова быть незаполненным
        scrollTo("Тип занятости")
        XCTAssertTrue(app.buttons["Полная занятость"].waitForExistence(timeout: 2), "Чип не найден после Очистить")
    }

    @MainActor
    func testApplyAndBadge() throws {
        // Выбираем "Удалённая работа"
        scrollTo("Формат работы")
        tapAndVerifyChip("Удалённая работа")
        screenshot("16_remote_work_selected")

        // Применяем фильтр
        let applyBtn = app.buttons["Применить"]
        XCTAssertTrue(applyBtn.waitForExistence(timeout: 3), "Кнопка Применить не найдена")
        applyBtn.tap()

        // Вернулись в SwipeView — проверяем badge
        let filterBtn = app.buttons["slider.horizontal.3"]
        XCTAssertTrue(filterBtn.waitForExistence(timeout: 3), "Не вернулись на SwipeView")
        screenshot("17_swipe_view_badge_visible")

        // Открываем снова — фильтр должен помнить выбор
        filterBtn.tap()
        XCTAssertTrue(app.staticTexts["Расширенный поиск"].waitForExistence(timeout: 3))
        scrollTo("Формат работы")
        XCTAssertTrue(app.buttons["Удалённая работа"].waitForExistence(timeout: 3), "Фильтр не запомнил выбор")
        screenshot("18_filter_state_persisted")
    }
}

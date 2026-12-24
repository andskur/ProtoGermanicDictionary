import XCTest

@MainActor
final class AppUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["Search"].waitForExistence(timeout: 20), "Search tab should appear after signed packs load")
        return app
    }

    private func tapTab(_ app: XCUIApplication, _ name: String) {
        let tabButton = app.tabBars.buttons[name]
        if tabButton.exists {
            tabButton.tap()
        } else {
            let fallback = app.buttons[name].firstMatch
            XCTAssertTrue(fallback.waitForExistence(timeout: 5), "Expected tab button \(name)")
            fallback.tap()
        }
    }

    func testSearchToWordAndDescendantsPath() {
        let app = launchApp()

        let searchField = app.textFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("horn\n")

        let hurna = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "hurną")).firstMatch
        XCTAssertTrue(hurna.waitForExistence(timeout: 10), "Expected hurną in search results for 'horn'")
        hurna.tap()

        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Why these runes")).firstMatch.waitForExistence(timeout: 10)
            || app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Why these runes")).firstMatch.exists)

        let fullTreeButton = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Open the full tree")).firstMatch
        for _ in 0..<8 where !fullTreeButton.exists {
            app.swipeUp()
        }
        XCTAssertTrue(fullTreeButton.waitForExistence(timeout: 5), "Expected link to full descendants tree")
        fullTreeButton.tap()

        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "37 languages")).firstMatch.waitForExistence(timeout: 10)
            || app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Descendants")).firstMatch.exists)
    }

    func testRunesWriteReadAndNamePath() {
        let app = launchApp()
        tapTab(app, "Runes")

        XCTAssertTrue(app.staticTexts["Runes"].waitForExistence(timeout: 5))
        app.buttons["Read"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Elder Futhark")).firstMatch.waitForExistence(timeout: 5)
            || app.buttons["\u{16A0}"].waitForExistence(timeout: 5))

        app.buttons["Name"].tap()
        XCTAssertTrue(app.switches.firstMatch.waitForExistence(timeout: 5)
            || app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Hlewagastiz")).firstMatch.waitForExistence(timeout: 10))
    }

    func testVerseAlliterateAndRhymePath() {
        let app = launchApp()
        tapTab(app, "Verse")

        XCTAssertTrue(app.staticTexts["Verse"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Rhymes on")).firstMatch.waitForExistence(timeout: 10))

        app.buttons["Alliterate"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Alliterates on")).firstMatch.waitForExistence(timeout: 10))
    }

    func testSavedWordsAndDraftsPath() {
        let app = launchApp()
        tapTab(app, "Saved")

        XCTAssertTrue(app.staticTexts["Saved"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Export"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Import"].exists)

        app.buttons["Drafts"].tap()
        let newDraft = app.buttons["New draft"]
        XCTAssertTrue(newDraft.waitForExistence(timeout: 5))
        newDraft.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "The app does not check grammar")).firstMatch.waitForExistence(timeout: 10))
    }

    private func returnToMoreRoot(_ app: XCUIApplication) {
        let navBack = app.navigationBars.buttons.firstMatch
        if navBack.waitForExistence(timeout: 2), navBack.isHittable {
            navBack.tap()
        } else if app.buttons["Back"].firstMatch.exists, app.buttons["Back"].firstMatch.isHittable {
            app.buttons["Back"].firstMatch.tap()
        } else {
            tapTab(app, "More")
        }

        if !app.staticTexts["More"].waitForExistence(timeout: 3) {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
            start.press(forDuration: 0.05, thenDragTo: end)
        }

        XCTAssertTrue(app.staticTexts["More"].waitForExistence(timeout: 5), "Expected to return to More root view")
    }

    func testMoreInscriptionsLabelsAndLicencesPath() {
        let app = launchApp()
        tapTab(app, "More")

        XCTAssertTrue(app.staticTexts["More"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Everything works offline")).firstMatch.exists)

        let inscriptionsRow = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Inscriptions")).firstMatch
        XCTAssertTrue(inscriptionsRow.waitForExistence(timeout: 5))
        inscriptionsRow.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "278")).firstMatch.waitForExistence(timeout: 10))
        returnToMoreRoot(app)

        let labelsRow = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "How to read the labels")).firstMatch
        XCTAssertTrue(labelsRow.waitForExistence(timeout: 5))
        labelsRow.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Word labels")).firstMatch.waitForExistence(timeout: 5))
        returnToMoreRoot(app)

        let licencesRow = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Data and licences")).firstMatch
        XCTAssertTrue(licencesRow.waitForExistence(timeout: 5))
        licencesRow.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Bundled fonts")).firstMatch.waitForExistence(timeout: 5))
    }
}

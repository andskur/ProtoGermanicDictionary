import XCTest

@MainActor
final class BackPositionUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(
            app.staticTexts["Words"].exists || app.staticTexts["Words"].waitForExistence(timeout: 25),
            "App should finish loading signed packs and show Words tab"
        )
        return app
    }

    private func tapTab(_ app: XCUIApplication, _ name: String) {
        let tabButton = app.tabBars.buttons[name]
        if tabButton.exists {
            tabButton.tap()
            return
        }
        // On side-rail layouts (e.g., iPhone Duo), toolbar actions share labels with tabs
        // (for example, the Save toggle becomes "Saved" above the "Saved" tab button).
        if name == "Saved" {
            let bookmarkTab = app.buttons.matching(
                NSPredicate(format: "label == 'Saved' AND identifier == 'bookmark'")
            ).firstMatch
            if bookmarkTab.exists || bookmarkTab.waitForExistence(timeout: 3) {
                bookmarkTab.tap()
                return
            }
        }
        let matching = app.buttons.matching(NSPredicate(format: "label == %@", name))
        XCTAssertTrue(matching.firstMatch.exists || matching.firstMatch.waitForExistence(timeout: 5), "Expected tab button \(name)")
        matching.element(boundBy: matching.count - 1).tap()
    }

    private func waitForBackButton(in app: XCUIApplication, timeout: TimeInterval = 5) -> XCUIElement? {
        let deadline = Date().addingTimeInterval(timeout)
        let navBack = app.navigationBars.buttons.matching(
            NSPredicate(format: "label != 'Save' AND label != 'Saved'")
        ).firstMatch
        let duoBack = app.buttons["BackButton"].firstMatch
        let genericBack = app.buttons["Back"].firstMatch

        while Date() < deadline {
            if navBack.exists && navBack.isHittable {
                return navBack
            }
            if duoBack.exists && duoBack.isHittable {
                return duoBack
            }
            if genericBack.exists && genericBack.isHittable {
                return genericBack
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        return nil
    }

    private func topChromeInsetY(in app: XCUIApplication, navTitle: String? = nil) -> CGFloat? {
        if let navTitle {
            let titleEl = app.staticTexts[navTitle].firstMatch
            if titleEl.exists && titleEl.frame.height > 0 && titleEl.frame.maxY > 0 && titleEl.frame.maxY <= 120 {
                return titleEl.frame.maxY
            }
            return 0
        }
        let navBar = app.navigationBars.firstMatch
        if navBar.exists && navBar.frame.height > 0 {
            return navBar.frame.maxY
        }
        return nil
    }

    private func navigateBack(app: XCUIApplication, useSwipe: Bool) {
        if useSwipe {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.015, dy: 0.5))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
            start.press(forDuration: 0.05, thenDragTo: end)
        } else {
            guard let backButton = waitForBackButton(in: app, timeout: 5) else {
                XCTFail("Expected navigation back button")
                return
            }
            backButton.tap()
        }
    }

    private func scrollDown(_ app: XCUIApplication, times: Int = 3) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.22))
        for _ in 0..<times {
            start.press(forDuration: 0.05, thenDragTo: end)
        }
    }

    private func openInscriptionsFromMore(_ app: XCUIApplication) {
        tapTab(app, "More")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Inscriptions")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 8), "Expected Inscriptions row in More")
        row.tap()
        XCTAssertTrue(
            app.buttons["inscriptions-with-photo-filter"].waitForExistence(timeout: 15),
            "Expected Inscriptions list to load"
        )
        // Wait for initial rows to settle
        Thread.sleep(forTimeInterval: 1.0)
    }

    /// Finds a hittable inscription row near the middle of the screen (has a signum like DR, N, G, U, Sö, KJ, etc.).
    private func visibleInscriptionButton(in app: XCUIApplication) -> XCUIElement? {
        let midY = app.frame.midY
        let buttons = app.scrollViews.buttons.allElementsBoundByIndex
        let candidates = buttons.filter { el in
            el.exists && el.isHittable
                && el.frame.minY > app.frame.minY + 140
                && el.frame.maxY < app.frame.maxY - 120
                && el.frame.height >= 50
                && !el.identifier.contains("filter")
                && !el.label.contains("With photo")
                && !el.label.contains("Region")
        }
        return candidates.min { abs($0.frame.midY - midY) < abs($1.frame.midY - midY) }
    }

    private func assertRowRestored(
        app: XCUIApplication,
        identifierLabel: String,
        expectedMinY: CGFloat,
        beforeInsetY: CGFloat? = nil,
        navTitle: String? = "Inscriptions",
        context: String,
        tolerance: CGFloat = 18
    ) {
        let match = app.scrollViews.buttons.matching(NSPredicate(format: "label == %@", identifierLabel)).firstMatch
        XCTAssertTrue(
            match.waitForExistence(timeout: 5),
            "[\(context)] Expected row '\(identifierLabel)' to remain visible after going back"
        )
        let afterInsetY = topChromeInsetY(in: app, navTitle: navTitle)
        let rawInsetShift: CGFloat
        if let beforeInsetY, let afterInsetY {
            rawInsetShift = afterInsetY - beforeInsetY
        } else {
            rawInsetShift = 0
        }
        // Only account for a top navigation chrome reveal (e.g., iPhone Duo auto-hiding title bar).
        let insetShift = (rawInsetShift >= 0 && rawInsetShift <= 100) ? rawInsetShift : 0
        let delta = abs((match.frame.minY - insetShift) - expectedMinY)
        XCTAssertLessThanOrEqual(
            delta,
            tolerance,
            "[\(context)] Row '\(identifierLabel)' jumped from minY=\(expectedMinY) to minY=\(match.frame.minY) (beforeInsetY=\(String(describing: beforeInsetY)), afterInsetY=\(String(describing: afterInsetY)), insetShift=\(insetShift), adjustedDelta=\(delta))"
        )
    }

    // MARK: - Inscriptions List

    func testInscriptionsListKeepsPositionOnBackButton() {
        let app = launchApp()
        openInscriptionsFromMore(app)

        scrollDown(app, times: 5)
        Thread.sleep(forTimeInterval: 0.4)

        guard let target = visibleInscriptionButton(in: app) else {
            XCTFail("Could not find a scrolled inscription row")
            return
        }
        let targetLabel = target.label
        let targetMinY = target.frame.minY
        let beforeInsetY = topChromeInsetY(in: app, navTitle: "Inscriptions")
        XCTAssertFalse(targetLabel.isEmpty)

        target.tap()
        Thread.sleep(forTimeInterval: 0.8)
        XCTAssertNotNil(waitForBackButton(in: app, timeout: 5), "Expected navigation back button on inscription detail")

        navigateBack(app: app, useSwipe: false)
        Thread.sleep(forTimeInterval: 0.8)

        assertRowRestored(app: app, identifierLabel: targetLabel, expectedMinY: targetMinY, beforeInsetY: beforeInsetY, context: "Inscriptions Back button")
    }

    func testInscriptionsListKeepsPositionOnSwipeBack() {
        let app = launchApp()
        openInscriptionsFromMore(app)

        scrollDown(app, times: 4)
        Thread.sleep(forTimeInterval: 0.4)

        guard let target = visibleInscriptionButton(in: app) else {
            XCTFail("Could not find a scrolled inscription row")
            return
        }
        let targetLabel = target.label
        let targetMinY = target.frame.minY
        let beforeInsetY = topChromeInsetY(in: app, navTitle: "Inscriptions")

        target.tap()
        Thread.sleep(forTimeInterval: 0.8)

        navigateBack(app: app, useSwipe: true)
        Thread.sleep(forTimeInterval: 0.8)

        assertRowRestored(app: app, identifierLabel: targetLabel, expectedMinY: targetMinY, beforeInsetY: beforeInsetY, context: "Inscriptions Swipe back")
    }

    func testInscriptionsListKeepsPositionWithPhotoFilterAndSearch() {
        let app = launchApp()
        openInscriptionsFromMore(app)

        let withPhoto = app.buttons["inscriptions-with-photo-filter"]
        withPhoto.tap()
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertEqual(withPhoto.value as? String, "On")

        scrollDown(app, times: 2)
        Thread.sleep(forTimeInterval: 0.4)

        guard let target = visibleInscriptionButton(in: app) else {
            XCTFail("Could not find a scrolled filtered inscription row")
            return
        }
        let targetLabel = target.label
        let targetMinY = target.frame.minY
        let beforeInsetY = topChromeInsetY(in: app, navTitle: "Inscriptions")

        target.tap()
        Thread.sleep(forTimeInterval: 0.8)

        navigateBack(app: app, useSwipe: false)
        Thread.sleep(forTimeInterval: 0.8)

        XCTAssertEqual(
            app.buttons["inscriptions-with-photo-filter"].value as? String,
            "On",
            "With photo filter must remain On after back"
        )
        assertRowRestored(app: app, identifierLabel: targetLabel, expectedMinY: targetMinY, beforeInsetY: beforeInsetY, context: "Inscriptions With photo")
    }

    func testInscriptionsTwoStepNavigationBackBack() {
        let app = launchApp()
        openInscriptionsFromMore(app)

        scrollDown(app, times: 3)
        Thread.sleep(forTimeInterval: 0.4)

        guard let target = visibleInscriptionButton(in: app) else {
            XCTFail("Could not find a scrolled inscription row")
            return
        }
        let targetLabel = target.label
        let targetMinY = target.frame.minY
        let beforeInsetY = topChromeInsetY(in: app, navTitle: "Inscriptions")

        target.tap()
        Thread.sleep(forTimeInterval: 1.0)

        // Scroll down on inscription page to try opening a linked word
        scrollDown(app, times: 4)
        Thread.sleep(forTimeInterval: 0.4)

        let wordButtons = app.scrollViews.buttons.allElementsBoundByIndex.filter { el in
            el.exists && el.isHittable
                && el.frame.minY > app.frame.minY + 120
                && el.frame.maxY < app.frame.maxY - 120
                && el.label.contains("*")
        }
        if let wordButton = wordButtons.first {
            let wordLabel = wordButton.label
            let wordMinY = wordButton.frame.minY
            let wordBeforeInsetY = topChromeInsetY(in: app)
            wordButton.tap()
            Thread.sleep(forTimeInterval: 1.0)

            // Back to inscription page
            navigateBack(app: app, useSwipe: false)
            Thread.sleep(forTimeInterval: 0.8)

            let restoredWord = app.scrollViews.buttons.matching(NSPredicate(format: "label == %@", wordLabel)).firstMatch
            XCTAssertTrue(restoredWord.waitForExistence(timeout: 5), "Inscription page should stay at Words in the dictionary after back")
            let wordInsetShift: CGFloat
            if let wordBeforeInsetY, let afterInset = topChromeInsetY(in: app) {
                let raw = afterInset - wordBeforeInsetY
                wordInsetShift = (raw >= 0 && raw <= 100) ? raw : 0
            } else {
                wordInsetShift = 0
            }
            XCTAssertLessThanOrEqual(abs((restoredWord.frame.minY - wordInsetShift) - wordMinY), 24, "Inscription page jumped on back")
        }

        // Back to inscriptions list
        navigateBack(app: app, useSwipe: false)
        Thread.sleep(forTimeInterval: 0.8)

        assertRowRestored(app: app, identifierLabel: targetLabel, expectedMinY: targetMinY, beforeInsetY: beforeInsetY, context: "Two-step back back")
    }

    // MARK: - Word Page, Descendants, Verse

    func testWordPageKeepsPositionAfterDescendants() {
        let app = launchApp()
        let searchField = app.textFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("horn")

        let hurna = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "hurną")).firstMatch
        XCTAssertTrue(hurna.waitForExistence(timeout: 10))
        hurna.tap()
        Thread.sleep(forTimeInterval: 1.0)

        let fullTree = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Open the full tree")).firstMatch
        for _ in 0..<8 {
            if fullTree.exists && fullTree.isHittable { break }
            scrollDown(app, times: 1)
        }
        XCTAssertTrue(fullTree.waitForExistence(timeout: 5), "Expected 'Open the full tree' button on hurną word page")
        let beforeMinY = fullTree.frame.minY

        fullTree.tap()
        Thread.sleep(forTimeInterval: 0.8)
        XCTAssertTrue(app.staticTexts["Descendants"].waitForExistence(timeout: 10))

        navigateBack(app: app, useSwipe: false)
        Thread.sleep(forTimeInterval: 0.8)

        XCTAssertTrue(fullTree.waitForExistence(timeout: 5), "Word page should stay scrolled to Descendants button after back")
        XCTAssertLessThanOrEqual(
            abs(fullTree.frame.minY - beforeMinY),
            24,
            "Word page jumped from minY=\(beforeMinY) to minY=\(fullTree.frame.minY)"
        )
    }

    func testVerseResultsStayVisibleWithoutSpinnerOnBack() {
        let app = launchApp()
        tapTab(app, "Verse")
        Thread.sleep(forTimeInterval: 1.0)

        // Scroll results and open a word hit
        let firstHit = app.scrollViews.buttons.allElementsBoundByIndex.first { el in
            el.exists && el.isHittable
                && el.frame.minY > app.frame.minY + 180
                && el.frame.maxY < app.frame.maxY - 120
                && el.label.contains("*")
        }
        guard let hit = firstHit else {
            XCTFail("Expected a verse result word row")
            return
        }
        let hitLabel = hit.label
        let hitMinY = hit.frame.minY
        hit.tap()
        Thread.sleep(forTimeInterval: 0.8)

        navigateBack(app: app, useSwipe: false)
        // Check immediately (no sleep!) that results are still visible, not replaced by a spinner
        XCTAssertFalse(
            app.staticTexts["Searching..."].exists,
            "Verse results must not flash a Searching... spinner on back"
        )
        let restored = app.scrollViews.buttons.matching(NSPredicate(format: "label == %@", hitLabel)).firstMatch
        XCTAssertTrue(restored.waitForExistence(timeout: 2), "Verse result '\(hitLabel)' should remain immediately visible on back")
        XCTAssertLessThanOrEqual(abs(restored.frame.minY - hitMinY), 24)
    }

    // MARK: - Words List, Backgrounding

    func testWordsListKeepsPositionOnBack() {
        let app = launchApp()
        let table = app.tables["words-table-view"].firstMatch
        XCTAssertTrue(table.waitForExistence(timeout: 5))

        scrollDown(app, times: 4)
        Thread.sleep(forTimeInterval: 0.3)

        let cells = table.cells.allElementsBoundByIndex.filter {
            $0.exists && $0.isHittable && $0.frame.minY > app.frame.minY + 180 && $0.frame.maxY < app.frame.maxY - 120
        }
        guard let target = cells.first else {
            XCTFail("Expected visible word cell")
            return
        }
        let targetID = target.identifier
        let targetMinY = target.frame.minY
        target.tap()
        Thread.sleep(forTimeInterval: 0.8)

        navigateBack(app: app, useSwipe: false)
        Thread.sleep(forTimeInterval: 0.5)

        let restored = table.cells[targetID].firstMatch
        XCTAssertTrue(restored.waitForExistence(timeout: 5), "Words row should stay visible on back")
        XCTAssertLessThanOrEqual(abs(restored.frame.minY - targetMinY), 18)
    }

    func testBackgroundAndForegroundPreservesWordPosition() {
        let app = launchApp()
        let searchField = app.textFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("horn")

        let hurna = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "hurną")).firstMatch
        XCTAssertTrue(hurna.waitForExistence(timeout: 10))
        hurna.tap()
        Thread.sleep(forTimeInterval: 1.0)

        let fullTree = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Open the full tree")).firstMatch
        for _ in 0..<8 {
            if fullTree.exists && fullTree.isHittable { break }
            scrollDown(app, times: 1)
        }
        XCTAssertTrue(fullTree.waitForExistence(timeout: 5))
        let beforeMinY = fullTree.frame.minY

        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 0.8)
        app.activate()
        Thread.sleep(forTimeInterval: 0.8)

        XCTAssertTrue(fullTree.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(abs(fullTree.frame.minY - beforeMinY), 18)
    }

    func testSavedWordsKeepsPositionOnBack() {
        let app = launchApp()
        let searchField = app.textFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("horn")

        let hurna = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "hurną")).firstMatch
        XCTAssertTrue(hurna.waitForExistence(timeout: 10))
        hurna.tap()
        let saveButton = app.buttons.matching(
            NSPredicate(format: "(label == 'Save' OR label == 'Saved') AND identifier != 'bookmark'")
        ).firstMatch
        XCTAssertTrue(saveButton.waitForExistence(timeout: 8))
        if saveButton.label == "Save" {
            saveButton.tap()
        }

        tapTab(app, "Saved")
        let savedRow = app.scrollViews.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "hurną")).firstMatch
        XCTAssertTrue(savedRow.waitForExistence(timeout: 8))
        let beforeMinY = savedRow.frame.minY
        savedRow.tap()
        Thread.sleep(forTimeInterval: 0.8)

        navigateBack(app: app, useSwipe: false)
        XCTAssertTrue(savedRow.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(abs(savedRow.frame.minY - beforeMinY), 18)
    }
}

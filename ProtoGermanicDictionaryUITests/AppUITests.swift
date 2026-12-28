import XCTest

@MainActor
final class AppUITests: XCTestCase {
    private static let allLetters: [String] = [
        "a", "b", "d", "e", "f", "g", "h", "i", "j", "k",
        "l", "m", "n", "o", "p", "r", "s", "t", "þ", "u",
        "w", "-",
    ]

    private static let sampleForwardLetters: [String] = ["a", "h", "s", "þ", "w", "-"]
    private static let sampleBackwardLetters: [String] = ["w", "a"]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launchApp(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = extraArguments
        app.launch()
        XCTAssertTrue(existsOrWait(app.staticTexts["Words"], timeout: 20), "Words tab should appear after signed packs load")
        return app
    }

    private func tapTab(_ app: XCUIApplication, _ name: String) {
        let tabButton = app.tabBars.buttons[name]
        if tabButton.exists {
            tabButton.tap()
        } else {
            let fallback = app.buttons[name].firstMatch
            XCTAssertTrue(existsOrWait(fallback, timeout: 5), "Expected tab button \(name)")
            fallback.tap()
        }
    }

    private func existsOrWait(_ element: XCUIElement, timeout: TimeInterval = 3) -> Bool {
        element.exists || element.waitForExistence(timeout: timeout)
    }

    private func waitForNonExistence(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        !element.exists || element.waitForNonExistence(timeout: timeout)
    }

    private func waitForKeyboard(_ app: XCUIApplication, visible: Bool, timeout: TimeInterval = 5, context: String) {
        let keyboard = app.keyboards.firstMatch
        if visible {
            XCTAssertTrue(existsOrWait(keyboard, timeout: timeout), "Expected keyboard to appear: \(context)")
        } else {
            XCTAssertTrue(waitForNonExistence(keyboard, timeout: timeout), "Expected keyboard to dismiss: \(context)")
        }
    }

    private func tapReturnKey(_ app: XCUIApplication) {
        let returnKey = app.keyboards.firstMatch.buttons.matching(
            NSPredicate(
                format: "label ==[c] 'search' OR label ==[c] 'done' OR label ==[c] 'return' OR label ==[c] 'go' OR identifier ==[c] 'search' OR identifier ==[c] 'done' OR identifier ==[c] 'return' OR identifier ==[c] 'go'"
            )
        ).firstMatch
        if returnKey.exists && returnKey.isHittable {
            returnKey.tap()
            return
        }
        app.typeText("\n")
    }

    private func dragDownInside(_ element: XCUIElement, app: XCUIApplication) {
        let keyboard = app.keyboards.firstMatch
        let kbTop = keyboard.exists ? keyboard.frame.minY : app.frame.maxY
        let useCandidate: Bool
        let frame: CGRect
        if element.exists {
            let candidate = element.frame
            useCandidate = candidate.height > 120 && candidate.minY < kbTop - 100
            frame = useCandidate ? candidate : app.frame
        } else {
            frame = app.frame
        }
        let visibleTop = max(frame.minY, 120)
        let visibleBottom = min(frame.maxY, kbTop - 24)
        let startY = visibleTop + (visibleBottom - visibleTop) * 0.30
        let endY = min(visibleBottom, startY + 200)
        let dragX = frame.midX
        let start = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: dragX, dy: startY))
        let end = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: dragX, dy: endY))
        start.press(forDuration: 0.05, thenDragTo: end)
    }

    private func firstVisibleLetterMatches(_ label: String, expectedLetter: String) -> Bool {
        let stripped = label.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "*", with: "")
        if expectedLetter == "-" {
            return stripped.hasPrefix("-")
        }
        guard let first = stripped.first else { return false }
        let s = String(first).lowercased()
        if expectedLetter == "þ" { return s == "þ" }
        if expectedLetter == "h" && s == "ƕ" { return true }
        if expectedLetter == "a" && s == "æ" { return true }
        let decomp = s.decomposedStringWithCanonicalMapping.unicodeScalars.filter {
            !$0.properties.generalCategory.isCombiningMarkForTest
        }
        let base = String(decomp.prefix(1))
        if expectedLetter == "a" && base == "æ" { return true }
        if expectedLetter == "o" && base == "ǫ" { return true }
        return base == expectedLetter
    }

    private func assertLetterJumpLanded(
        _ app: XCUIApplication,
        letter: String,
        searchField: XCUIElement,
        context: String
    ) {
        let railItem = app.buttons["alphabet-\(letter)"].firstMatch
        XCTAssertTrue(existsOrWait(railItem, timeout: 3), "[\(context)] Missing rail item for \(letter)")

        // Active marker should match the jumped letter.
        XCTAssertTrue(railItem.isSelected, "[\(context)] Expected alphabet-\(letter) to be marked selected")

        // Header should exist and not sit hidden behind the pinned search box.
        let table = app.tables["words-table-view"].firstMatch
        let header = table.otherElements["section-header-\(letter)"].firstMatch
        XCTAssertTrue(existsOrWait(header, timeout: 3), "[\(context)] Missing section header for \(letter)")
        XCTAssertGreaterThanOrEqual(
            header.frame.minY,
            searchField.frame.maxY - 4,
            "[\(context)] Header \(letter) minY (\(header.frame.minY)) overlapped search field maxY (\(searchField.frame.maxY))"
        )

        // First word of the section must be visible and start with that letter.
        let firstRow = table.cells["word-row-\(letter)-0"].firstMatch
        XCTAssertTrue(existsOrWait(firstRow, timeout: 3), "[\(context)] Missing first word row for \(letter)")
        XCTAssertTrue(
            firstRow.frame.minY >= header.frame.minY - 2,
            "[\(context)] First word row for \(letter) should sit below header"
        )
        XCTAssertTrue(
            firstVisibleLetterMatches(firstRow.label, expectedLetter: letter),
            "[\(context)] First word '\(firstRow.label)' does not belong to letter '\(letter)'"
        )
    }

    // MARK: - Words Tab & Search

    func testWordsSearchToWordAndDescendantsPath() {
        let app = launchApp()

        let rail = app.buttons["alphabet-a"].firstMatch
        XCTAssertTrue(existsOrWait(rail, timeout: 5), "Alphabet rail should appear on Words tab")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Browse all")).firstMatch.exists, "Old Browse all button should be removed")

        let searchField = app.textFields.firstMatch
        XCTAssertTrue(existsOrWait(searchField, timeout: 5))
        searchField.tap()
        searchField.typeText("horn")

        // Side alphabet hides while searching.
        XCTAssertTrue(waitForNonExistence(rail, timeout: 3), "Alphabet rail must hide while search query is non-empty")

        let hurna = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "hurną")).firstMatch
        XCTAssertTrue(existsOrWait(hurna, timeout: 10), "Expected hurną in search results for 'horn'")
        // Single tap opens the word AND closes the keyboard.
        hurna.tap()
        waitForKeyboard(app, visible: false, context: "Opening word from search result")

        XCTAssertTrue(existsOrWait(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Why these runes")).firstMatch, timeout: 10)
            || app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Why these runes")).firstMatch.exists)

        let fullTreeButton = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Open the full tree")).firstMatch
        for _ in 0..<8 where !fullTreeButton.exists {
            app.swipeUp()
        }
        XCTAssertTrue(existsOrWait(fullTreeButton, timeout: 5), "Expected link to full descendants tree")
        fullTreeButton.tap()

        XCTAssertTrue(existsOrWait(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "37 languages")).firstMatch, timeout: 10)
            || app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Descendants")).firstMatch.exists)

        // Return to Words and clear search to verify A-Z list & rail return.
        tapTab(app, "Words")
        for _ in 0..<4 {
            let back = app.navigationBars.buttons.matching(
                NSPredicate(format: "label != 'Save' AND label != 'Saved'")
            ).firstMatch
            guard back.exists && back.isHittable else { break }
            back.tap()
        }
        let clearButton = app.buttons["Clear search"]
        if existsOrWait(clearButton, timeout: 3) {
            clearButton.tap()
        }
        XCTAssertTrue(existsOrWait(rail, timeout: 5), "Alphabet rail should return after clearing search")
    }

    // MARK: - Alphabet Rail (Forwards, Backwards, Slide, Filter, Large Text)

    func testAlphabetJumpEveryLetterForwardsAndBackwards() {
        let app = launchApp()
        let searchField = app.textFields.firstMatch
        XCTAssertTrue(existsOrWait(searchField, timeout: 5))

        let useSample = ProcessInfo.processInfo.environment["WURDA_ALPHABET_SAMPLE"] == "1"
        let forwardLetters = useSample ? Self.sampleForwardLetters : Self.allLetters
        let backwardLetters = useSample ? Self.sampleBackwardLetters : Array(Self.allLetters.reversed())

        // Forward pass through letters.
        for letter in forwardLetters {
            let railItem = app.buttons["alphabet-\(letter)"].firstMatch
            XCTAssertTrue(existsOrWait(railItem, timeout: 5), "Missing rail item \(letter)")
            railItem.tap()
            assertLetterJumpLanded(app, letter: letter, searchField: searchField, context: "forward-\(letter)")
        }

        // Backward pass through letters.
        for letter in backwardLetters {
            let railItem = app.buttons["alphabet-\(letter)"].firstMatch
            XCTAssertTrue(existsOrWait(railItem, timeout: 3), "Missing rail item \(letter)")
            railItem.tap()
            assertLetterJumpLanded(app, letter: letter, searchField: searchField, context: "backward-\(letter)")
        }

        // Slide finger along the alphabet rail: A -> W -> D.
        let railA = app.buttons["alphabet-a"].firstMatch
        let railW = app.buttons["alphabet-w"].firstMatch
        let railD = app.buttons["alphabet-d"].firstMatch
        railA.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: railW.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        assertLetterJumpLanded(app, letter: "w", searchField: searchField, context: "drag-to-w")

        railW.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: railD.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        assertLetterJumpLanded(app, letter: "d", searchField: searchField, context: "drag-to-d")

        // Filter by kind ("Verbs") and jump to Þ, W, and A.
        let filterButton = app.buttons["words-kind-filter"].firstMatch
        XCTAssertTrue(existsOrWait(filterButton, timeout: 5))
        filterButton.tap()
        let verbsOption = app.buttons["Verbs"].firstMatch
        XCTAssertTrue(existsOrWait(verbsOption, timeout: 5))
        verbsOption.tap()

        for letter in ["þ", "w", "a"] {
            let railItem = app.buttons["alphabet-\(letter)"].firstMatch
            if existsOrWait(railItem, timeout: 3) {
                railItem.tap()
                assertLetterJumpLanded(app, letter: letter, searchField: searchField, context: "verbs-\(letter)")
            }
        }
    }

    func testAlphabetJumpWithLargeText() {
        let app = launchApp(extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"])
        let searchField = app.textFields.firstMatch
        XCTAssertTrue(existsOrWait(searchField, timeout: 5))

        for letter in ["h", "þ", "w", "-", "a"] {
            let railItem = app.buttons["alphabet-\(letter)"].firstMatch
            XCTAssertTrue(existsOrWait(railItem, timeout: 5), "Missing rail item \(letter) at large text")
            railItem.tap()
            assertLetterJumpLanded(app, letter: letter, searchField: searchField, context: "axl-\(letter)")
        }
    }

    // MARK: - Keyboard Dismissal Across Every Screen

    func testKeyboardDismissalAcrossAllScreens() {
        let app = launchApp()

        // 1. Words search: Return closes; empty tap closes; drag closes; tab switch closes when tab bar is hittable (iPad).
        let wordsSearch = app.textFields.firstMatch
        XCTAssertTrue(existsOrWait(wordsSearch, timeout: 5))
        wordsSearch.tap()
        waitForKeyboard(app, visible: true, context: "Words search open")
        tapReturnKey(app)
        waitForKeyboard(app, visible: false, context: "Words search return key")

        wordsSearch.tap()
        waitForKeyboard(app, visible: true, context: "Words search reopen for empty tap")
        app.staticTexts["Words"].tap()
        waitForKeyboard(app, visible: false, context: "Words search tap outside")

        wordsSearch.tap()
        waitForKeyboard(app, visible: true, context: "Words search reopen for drag")
        let table = app.tables["words-table-view"].firstMatch
        XCTAssertTrue(existsOrWait(table, timeout: 3))
        dragDownInside(table, app: app)
        waitForKeyboard(app, visible: false, context: "Words table drag dismisses keyboard")

        wordsSearch.tap()
        waitForKeyboard(app, visible: true, context: "Words search reopen for tab switch")
        let runesTab = app.tabBars.buttons["Runes"]
        if runesTab.exists && runesTab.isHittable {
            runesTab.tap()
            waitForKeyboard(app, visible: false, context: "Switching tab from Words to Runes")
        } else {
            app.staticTexts["Words"].tap()
            waitForKeyboard(app, visible: false, context: "Words search dismiss before switching to Runes")
            tapTab(app, "Runes")
        }

        // 2. Runes Write: Return, tap empty area, drag, and switching mode.
        let writeField = app.textFields["Proto-Germanic word or name"].firstMatch
        XCTAssertTrue(existsOrWait(writeField, timeout: 5))
        writeField.tap()
        waitForKeyboard(app, visible: true, context: "Runes Write open")
        tapReturnKey(app)
        waitForKeyboard(app, visible: false, context: "Runes Write return key")

        writeField.tap()
        waitForKeyboard(app, visible: true, context: "Runes Write reopen for tap")
        app.staticTexts["Runes"].tap()
        waitForKeyboard(app, visible: false, context: "Runes Write tap outside")

        writeField.tap()
        waitForKeyboard(app, visible: true, context: "Runes Write reopen for drag")
        dragDownInside(app.scrollViews.firstMatch, app: app)
        waitForKeyboard(app, visible: false, context: "Runes Write drag down")

        writeField.tap()
        waitForKeyboard(app, visible: true, context: "Runes Write reopen for mode switch")
        app.buttons["Read"].tap()
        waitForKeyboard(app, visible: false, context: "Switching Runes mode from Write to Read")

        // 3. Runes Read: Return and tap empty area.
        let readField = app.textFields["Elder Futhark runes input"].firstMatch
        XCTAssertTrue(existsOrWait(readField, timeout: 5))
        readField.tap()
        waitForKeyboard(app, visible: true, context: "Runes Read open")
        tapReturnKey(app)
        waitForKeyboard(app, visible: false, context: "Runes Read return key")

        readField.tap()
        waitForKeyboard(app, visible: true, context: "Runes Read reopen for tap")
        app.staticTexts["Runes"].tap()
        waitForKeyboard(app, visible: false, context: "Runes Read tap outside")

        // 4. Runes Name picker sheet: search bar opens keyboard -> drag closes when empty; Return closes with query -> Cancel.
        app.buttons["Name"].tap()
        let firstPart = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "First part")).firstMatch
        XCTAssertTrue(existsOrWait(firstPart, timeout: 5))
        firstPart.tap()
        let nameSearch = app.searchFields.firstMatch
        XCTAssertTrue(existsOrWait(nameSearch, timeout: 5))
        nameSearch.tap()
        waitForKeyboard(app, visible: true, context: "Name picker search open")
        dragDownInside(app.collectionViews.firstMatch, app: app)
        waitForKeyboard(app, visible: false, context: "Name picker drag down")
        nameSearch.tap()
        waitForKeyboard(app, visible: true, context: "Name picker search reopen for return")
        nameSearch.typeText("w")
        tapReturnKey(app)
        waitForKeyboard(app, visible: false, context: "Name picker search return key")
        let firstMatchInPicker = app.collectionViews.firstMatch.buttons.firstMatch
        if firstMatchInPicker.exists && firstMatchInPicker.isHittable {
            firstMatchInPicker.tap()
        } else if app.buttons["Cancel"].firstMatch.exists && app.buttons["Cancel"].firstMatch.isHittable {
            app.buttons["Cancel"].firstMatch.tap()
        } else {
            let dragStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.10))
            let dragEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
            dragStart.press(forDuration: 0.05, thenDragTo: dragEnd)
        }
        XCTAssertTrue(waitForNonExistence(app.searchFields.firstMatch, timeout: 5), "Expected Name picker sheet to close before switching tab")

        // 5. Verse: Return, tap empty area, drag, and mode switch.
        tapTab(app, "Verse")
        let verseField = app.textFields.firstMatch
        XCTAssertTrue(existsOrWait(verseField, timeout: 5))
        verseField.tap()
        waitForKeyboard(app, visible: true, context: "Verse open")
        tapReturnKey(app)
        waitForKeyboard(app, visible: false, context: "Verse return key")

        verseField.tap()
        waitForKeyboard(app, visible: true, context: "Verse reopen for tap")
        app.staticTexts["Verse"].tap()
        waitForKeyboard(app, visible: false, context: "Verse tap outside")

        verseField.tap()
        waitForKeyboard(app, visible: true, context: "Verse reopen for drag")
        dragDownInside(app.scrollViews.firstMatch, app: app)
        waitForKeyboard(app, visible: false, context: "Verse drag down")

        verseField.tap()
        waitForKeyboard(app, visible: true, context: "Verse reopen for mode switch")
        app.buttons["Alliterate"].tap()
        waitForKeyboard(app, visible: false, context: "Switching Verse mode to Alliterate")

        // 6. More -> Inscriptions: Return and drag down.
        tapTab(app, "More")
        let inscriptionsRow = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Inscriptions")).firstMatch
        XCTAssertTrue(existsOrWait(inscriptionsRow, timeout: 5))
        inscriptionsRow.tap()
        let insSearch = app.textFields.firstMatch
        XCTAssertTrue(existsOrWait(insSearch, timeout: 5))
        insSearch.tap()
        waitForKeyboard(app, visible: true, context: "Inscriptions search open")
        tapReturnKey(app)
        waitForKeyboard(app, visible: false, context: "Inscriptions search return key")

        insSearch.tap()
        waitForKeyboard(app, visible: true, context: "Inscriptions search reopen for drag")
        dragDownInside(app.scrollViews.firstMatch, app: app)
        waitForKeyboard(app, visible: false, context: "Inscriptions drag down")

        // 7. Saved -> Drafts: title Return, drag down, and add-word sheet free text & search Return.
        tapTab(app, "Saved")
        app.buttons["Drafts"].tap()
        let newDraft = app.buttons["New draft"]
        XCTAssertTrue(existsOrWait(newDraft, timeout: 5))
        newDraft.tap()
        let titleField = app.textFields["Draft title"].firstMatch
        XCTAssertTrue(existsOrWait(titleField, timeout: 5))
        titleField.tap()
        waitForKeyboard(app, visible: true, context: "Draft title open")
        tapReturnKey(app)
        waitForKeyboard(app, visible: false, context: "Draft title return key")

        titleField.tap()
        waitForKeyboard(app, visible: true, context: "Draft title reopen for drag")
        dragDownInside(app.scrollViews.firstMatch, app: app)
        waitForKeyboard(app, visible: false, context: "Draft title drag down")

        let addWordButton = app.buttons["Add a word"].firstMatch
        XCTAssertTrue(existsOrWait(addWordButton, timeout: 5))
        addWordButton.tap()
        let freeText = app.textFields["Proto-Germanic word"].firstMatch
        XCTAssertTrue(existsOrWait(freeText, timeout: 5))
        freeText.tap()
        waitForKeyboard(app, visible: true, context: "Draft add-word free text open")
        tapReturnKey(app)
        waitForKeyboard(app, visible: false, context: "Draft add-word free text return key")

        let addSearch = app.searchFields.firstMatch
        if existsOrWait(addSearch, timeout: 3) {
            addSearch.tap()
            waitForKeyboard(app, visible: true, context: "Draft add-word search open")
            addSearch.typeText("h")
            tapReturnKey(app)
            waitForKeyboard(app, visible: false, context: "Draft add-word search return key")
        }
        let addFirstResult = app.collectionViews.firstMatch.buttons.firstMatch
        if addFirstResult.exists && addFirstResult.isHittable {
            addFirstResult.tap()
        } else if app.buttons["Cancel"].firstMatch.exists && app.buttons["Cancel"].firstMatch.isHittable {
            app.buttons["Cancel"].firstMatch.tap()
        } else {
            let dragStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.10))
            let dragEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
            dragStart.press(forDuration: 0.05, thenDragTo: dragEnd)
        }
    }

    // MARK: - Existing Feature Paths

    func testRunesWriteReadAndNamePath() {
        let app = launchApp()
        tapTab(app, "Runes")

        XCTAssertTrue(existsOrWait(app.staticTexts["Runes"], timeout: 5))
        app.buttons["Read"].tap()
        XCTAssertTrue(existsOrWait(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Elder Futhark")).firstMatch, timeout: 5)
            || existsOrWait(app.buttons["\u{16A0}"], timeout: 5))

        app.buttons["Name"].tap()
        XCTAssertTrue(existsOrWait(app.switches.firstMatch, timeout: 5)
            || existsOrWait(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Hlewagastiz")).firstMatch, timeout: 10))
    }

    func testVerseAlliterateAndRhymePath() {
        let app = launchApp()
        tapTab(app, "Verse")

        XCTAssertTrue(existsOrWait(app.staticTexts["Verse"], timeout: 5))
        XCTAssertTrue(existsOrWait(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Rhymes on")).firstMatch, timeout: 10))

        app.buttons["Alliterate"].tap()
        XCTAssertTrue(existsOrWait(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Alliterates on")).firstMatch, timeout: 10))
    }

    func testSavedWordsAndDraftsPath() {
        let app = launchApp()
        tapTab(app, "Saved")

        XCTAssertTrue(existsOrWait(app.staticTexts["Saved"], timeout: 5))
        XCTAssertTrue(existsOrWait(app.buttons["Export"], timeout: 5))
        XCTAssertTrue(app.buttons["Import"].exists)

        app.buttons["Drafts"].tap()
        let newDraft = app.buttons["New draft"]
        XCTAssertTrue(existsOrWait(newDraft, timeout: 5))
        newDraft.tap()
        XCTAssertTrue(existsOrWait(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "The app does not check grammar")).firstMatch, timeout: 10))
    }

    private func returnToMoreRoot(_ app: XCUIApplication) {
        let inscriptionsRow = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Inscriptions")).firstMatch
        if app.staticTexts["More"].exists && inscriptionsRow.exists {
            return
        }

        let sidebarMoreBack = app.buttons["inscriptions-back-to-more"].firstMatch
        if sidebarMoreBack.exists && sidebarMoreBack.isHittable {
            sidebarMoreBack.tap()
            if existsOrWait(app.staticTexts["More"], timeout: 3) {
                return
            }
        }

        let navBack = app.navigationBars.buttons.matching(
            NSPredicate(format: "label != 'Save' AND label != 'Saved'")
        ).firstMatch
        if existsOrWait(navBack, timeout: 2), navBack.isHittable {
            navBack.tap()
        } else if app.buttons["Back"].firstMatch.exists, app.buttons["Back"].firstMatch.isHittable {
            app.buttons["Back"].firstMatch.tap()
        } else {
            tapTab(app, "More")
        }

        if !existsOrWait(app.staticTexts["More"], timeout: 3) {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
            start.press(forDuration: 0.05, thenDragTo: end)
        }

        XCTAssertTrue(existsOrWait(app.staticTexts["More"], timeout: 5), "Expected to return to More root view")
    }

    func testMoreFeaturedInscriptionsLabelsAndLicencesPath() {
        let app = launchApp()
        tapTab(app, "More")

        XCTAssertTrue(existsOrWait(app.staticTexts["More"], timeout: 5))

        // Word of the day and Carved in runes must appear above Inscriptions.
        let wotd = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Word of the day")).firstMatch
        let carvedHeader = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Carved in runes")).firstMatch
        let inscriptionsRow = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Inscriptions")).firstMatch
        XCTAssertTrue(existsOrWait(wotd, timeout: 10), "Expected Word of the day on More tab")
        XCTAssertTrue(existsOrWait(carvedHeader, timeout: 10), "Expected Carved in runes on More tab")
        XCTAssertTrue(existsOrWait(inscriptionsRow, timeout: 5))
        XCTAssertLessThan(wotd.frame.minY, inscriptionsRow.frame.minY, "Word of the day should sit above Inscriptions")
        XCTAssertLessThan(carvedHeader.frame.minY, inscriptionsRow.frame.minY, "Carved in runes should sit above Inscriptions")

        // Verify tapping Word of the day opens a word detail view.
        wotd.tap()
        XCTAssertTrue(existsOrWait(app.buttons["Save"], timeout: 10) || app.buttons["Saved"].exists, "Expected WordDetailView after tapping Word of the day")
        returnToMoreRoot(app)

        inscriptionsRow.tap()
        XCTAssertTrue(existsOrWait(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "278")).firstMatch, timeout: 10))
        returnToMoreRoot(app)

        let labelsRow = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "How to read the labels")).firstMatch
        for _ in 0..<4 where !labelsRow.isHittable { app.swipeUp() }
        XCTAssertTrue(existsOrWait(labelsRow, timeout: 5))
        labelsRow.tap()
        XCTAssertTrue(existsOrWait(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Word labels")).firstMatch, timeout: 5))
        returnToMoreRoot(app)

        let licencesRow = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Data and licences")).firstMatch
        for _ in 0..<4 where !licencesRow.isHittable { app.swipeUp() }
        XCTAssertTrue(existsOrWait(licencesRow, timeout: 5))
        licencesRow.tap()
        XCTAssertTrue(existsOrWait(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Bundled fonts")).firstMatch, timeout: 5))
    }

    func testIPadWordsSplitViewAndTwoColumnWordPage() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "iPad split layout test")
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = launchApp()

        let table = app.tables["words-table-view"].firstMatch
        let search = app.textFields["words-search-field"].firstMatch
        let rail = app.otherElements["words-alphabet-rail"].firstMatch
        XCTAssertTrue(table.waitForExistence(timeout: 10), "Words table should be visible in left pane")
        XCTAssertTrue(search.waitForExistence(timeout: 10), "Search field should be visible in left pane")
        XCTAssertTrue(rail.waitForExistence(timeout: 10), "Alphabet rail should be visible in left pane")
        XCTAssertTrue(
            app.buttons["Save"].waitForExistence(timeout: 10) || app.buttons["Saved"].exists,
            "Default Word of the Day should be open on the right pane"
        )

        // Confirm search box leading edge aligns with list text leading edge.
        let headerA = table.staticTexts["section-header-a"].firstMatch
        if headerA.waitForExistence(timeout: 5) {
            XCTAssertLessThanOrEqual(
                abs(search.frame.minX - headerA.frame.minX),
                6,
                "Search box and list header should share leading alignment"
            )
        }

        // Jump to H and open hurna without moving the list.
        let letterH = app.buttons["alphabet-h"].firstMatch
        XCTAssertTrue(letterH.waitForExistence(timeout: 5))
        letterH.tap()

        let hurnaCell = table.cells.matching(NSPredicate(format: "label CONTAINS[c] %@", "hurną")).firstMatch
        if !hurnaCell.waitForExistence(timeout: 5) {
            search.tap()
            search.typeText("hurna")
            let hurnaHit = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "horn")).firstMatch
            XCTAssertTrue(hurnaHit.waitForExistence(timeout: 10))
            hurnaHit.tap()
        } else {
            let beforeY = hurnaCell.frame.minY
            hurnaCell.tap()
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "hurną")).firstMatch.waitForExistence(timeout: 10))
            let afterY = hurnaCell.frame.minY
            XCTAssertLessThanOrEqual(abs(afterY - beforeY), 2, "Choosing a word must not scroll the list")
        }

        let formsCard = app.otherElements["word-card-forms"].firstMatch
        let carvedCard = app.otherElements["word-card-carved-on"].firstMatch
        XCTAssertTrue(formsCard.waitForExistence(timeout: 10), "Forms card should appear on wide word page")
        XCTAssertTrue(carvedCard.waitForExistence(timeout: 10), "Carved on card should appear on wide word page")
        XCTAssertLessThan(
            formsCard.frame.minX,
            carvedCard.frame.minX,
            "Forms should sit in the left column and Carved on in the right column"
        )
    }

    func testIPadRotationPreservesOpenWordAndSearch() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "iPad split layout test")
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = launchApp()

        let search = app.textFields["words-search-field"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("wolf")

        let wulfaz = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "wulfaz")).firstMatch
        XCTAssertTrue(wulfaz.waitForExistence(timeout: 10))
        wulfaz.tap()

        XCTAssertTrue(app.otherElements["word-card-forms"].firstMatch.waitForExistence(timeout: 10))

        XCUIDevice.shared.orientation = .portrait
        XCTAssertEqual(search.value as? String, "wolf")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "wulfaz")).firstMatch.waitForExistence(timeout: 5))

        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertEqual(search.value as? String, "wolf")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "wulfaz")).firstMatch.waitForExistence(timeout: 5))
    }

    func testIPadSavedAndMoreInscriptionsSplitAndWideTabs() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "iPad split layout test")
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = launchApp()

        tapTab(app, "Saved")
        XCTAssertTrue(app.staticTexts["Saved"].waitForExistence(timeout: 5))
        app.buttons["Drafts"].firstMatch.tap()
        let newDraft = app.buttons["New draft"].firstMatch
        XCTAssertTrue(newDraft.waitForExistence(timeout: 5))
        newDraft.tap()
        XCTAssertTrue(app.textFields["Draft title"].waitForExistence(timeout: 10), "Draft editor should open in right pane")

        tapTab(app, "More")
        let inscriptionsRow = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Inscriptions")).firstMatch
        XCTAssertTrue(inscriptionsRow.waitForExistence(timeout: 10))
        inscriptionsRow.tap()
        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "278")).firstMatch.waitForExistence(timeout: 10),
            "Inscriptions count should stay visible in left pane"
        )
        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Scandinavian Runic-text Database")).firstMatch.waitForExistence(timeout: 10),
            "First inscription detail should open in right pane"
        )

        tapTab(app, "Runes")
        XCTAssertTrue(app.staticTexts["Why these runes"].waitForExistence(timeout: 10))

        tapTab(app, "Verse")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Rhymes on")).firstMatch.waitForExistence(timeout: 10))
    }

    // MARK: - Inscription Photo Viewer Gestures

    func testInscriptionPhotoViewerSwipeAndDismissSyncsCarousel() {
        let app = launchApp()
        tapTab(app, "More")

        let inscriptionsRow = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Inscriptions")).firstMatch
        XCTAssertTrue(existsOrWait(inscriptionsRow, timeout: 10), "Expected Inscriptions row in More tab")
        inscriptionsRow.tap()

        let insSearch = app.textFields.firstMatch
        XCTAssertTrue(existsOrWait(insSearch, timeout: 10), "Expected Inscriptions search field")
        insSearch.tap()
        insSearch.typeText("N KJ72")
        tapReturnKey(app)

        let kj72Row = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "N KJ72")).firstMatch
        XCTAssertTrue(existsOrWait(kj72Row, timeout: 10), "Expected N KJ72 row in search results")
        kj72Row.tap()

        let carouselCount = app.staticTexts["inscription-photo-count"].firstMatch
        XCTAssertTrue(existsOrWait(carouselCount, timeout: 10), "Expected photo carousel counter on N KJ72")
        XCTAssertTrue(
            carouselCount.label.contains("1 of 3"),
            "Expected carousel to start on 1 of 3, got '\(carouselCount.label)'"
        )

        let photoButton = app.buttons["inscription-photo-button"].firstMatch
        XCTAssertTrue(existsOrWait(photoButton, timeout: 5), "Expected tappable photo button on N KJ72")
        photoButton.tap()

        let closeButton = app.buttons["inscription-photo-close"].firstMatch
        XCTAssertTrue(existsOrWait(closeButton, timeout: 5), "Expected full-screen photo viewer close button")
        let viewerCount = app.staticTexts["inscription-photo-viewer-count"].firstMatch
        XCTAssertTrue(existsOrWait(viewerCount, timeout: 5), "Expected viewer counter label")
        XCTAssertTrue(
            viewerCount.label.contains("1 of 3"),
            "Expected viewer to start on 1 of 3, got '\(viewerCount.label)'"
        )

        let viewerImage = app.images["inscription-photo-viewer-image"].firstMatch
        XCTAssertTrue(existsOrWait(viewerImage, timeout: 5), "Expected zoomable viewer image")

        // Swipe left: 1 of 3 -> 2 of 3
        let leftStart = viewerImage.coordinate(withNormalizedOffset: CGVector(dx: 0.82, dy: 0.5))
        let leftEnd = viewerImage.coordinate(withNormalizedOffset: CGVector(dx: 0.14, dy: 0.5))
        leftStart.press(forDuration: 0.05, thenDragTo: leftEnd)
        let count2Predicate = NSPredicate(format: "label CONTAINS[c] '2 of 3'")
        expectation(for: count2Predicate, evaluatedWith: viewerCount)
        waitForExpectations(timeout: 5)

        // Swipe left again: 2 of 3 -> 3 of 3
        leftStart.press(forDuration: 0.05, thenDragTo: leftEnd)
        let count3Predicate = NSPredicate(format: "label CONTAINS[c] '3 of 3'")
        expectation(for: count3Predicate, evaluatedWith: viewerCount)
        waitForExpectations(timeout: 5)

        // Swipe down to close the viewer.
        let downStart = viewerImage.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.30))
        let downEnd = viewerImage.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.88))
        downStart.press(forDuration: 0.05, thenDragTo: downEnd)
        XCTAssertTrue(waitForNonExistence(closeButton, timeout: 5), "Swipe down should dismiss the photo viewer")

        // Small carousel should now show photo 3 of 3.
        XCTAssertTrue(existsOrWait(carouselCount, timeout: 5), "Expected carousel counter after closing viewer")
        expectation(for: count3Predicate, evaluatedWith: carouselCount)
        waitForExpectations(timeout: 5)
    }
}

private extension Unicode.GeneralCategory {
    var isCombiningMarkForTest: Bool {
        switch self {
        case .nonspacingMark, .spacingMark, .enclosingMark:
            return true
        default:
            return false
        }
    }
}

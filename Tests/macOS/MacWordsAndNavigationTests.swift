import AppKit
import Foundation
import WurdaDictionaryCore
import WurdaDictionaryMac
import XCTest
@testable import ProtoGermanicDictionaryMac

final class MacWordsAndNavigationTests: XCTestCase {
    func testMacNavigationHistoryBackForwardAndDeduplication() {
        var history = MacNavigationHistory()
        XCTAssertFalse(history.canGoBack)
        XCTAssertFalse(history.canGoForward)

        history.seedIfEmpty(.word("gem-pro/hurna-1"))
        XCTAssertEqual(history.current, .word("gem-pro/hurna-1"))
        XCTAssertFalse(history.canGoBack)

        // Duplicate open does not add to back stack.
        history.open(.word("gem-pro/hurna-1"))
        XCTAssertFalse(history.canGoBack)

        history.open(.inscription("dr-12"))
        history.open(.word("gem-pro/hrabnaz-1"))
        XCTAssertTrue(history.canGoBack)
        XCTAssertFalse(history.canGoForward)

        XCTAssertEqual(history.goBack(), .inscription("dr-12"))
        XCTAssertTrue(history.canGoForward)
        XCTAssertEqual(history.goBack(), .word("gem-pro/hurna-1"))
        XCTAssertFalse(history.canGoBack)

        XCTAssertEqual(history.goForward(), .inscription("dr-12"))
        // Opening a new destination clears forward stack.
        history.open(.word("gem-pro/wulfaz-1"))
        XCTAssertFalse(history.canGoForward)
        XCTAssertEqual(history.current, .word("gem-pro/wulfaz-1"))
    }

    @MainActor
    func testMacSidebarSectionsHaveNineItemsWithShortcuts1Through9() {
        let groups = ProtoGermanicConfig.current.macSidebarGroups
        XCTAssertEqual(groups.map(\.title), ["Dictionary", "Tools", "Library"])
        let items = groups.flatMap(\.items)
        XCTAssertEqual(items.count, 9)
        let model = MacAppModel(config: ProtoGermanicConfig.current)
        XCTAssertEqual(
            model.availableItems.compactMap { model.shortcutCharacter(for: $0).map(String.init) },
            ["1", "2", "3", "4", "5", "6", "7", "8", "9"]
        )
        XCTAssertEqual(groups[0].items.map(\.defaultTitle), ["Words", "Word of the day", "Carved in runes"])
        XCTAssertEqual(groups[1].items.map(\.defaultTitle), ["Runes", "Names", "Verse"])
        XCTAssertEqual(groups[2].items.map(\.defaultTitle), ["Saved words", "Compare", "Drafts"])
    }

    @MainActor
    func testMacAppModelPersistsSectionAndSidebarVisibility() {
        let suiteName = "wurda-mac-model-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let model = MacAppModel(config: ProtoGermanicConfig.current, defaults: defaults)
        XCTAssertEqual(model.selectedSection, .words)
        XCTAssertEqual(model.columnVisibility, .all)

        model.selectSection(.carvedInRunes)
        model.columnVisibility = .detailOnly

        let reloaded = MacAppModel(config: ProtoGermanicConfig.current, defaults: defaults)
        XCTAssertEqual(reloaded.selectedSection, .carvedInRunes)
        XCTAssertEqual(reloaded.columnVisibility, .detailOnly)
    }

    @MainActor
    func testMacCopyRunesCopiesElderFutharkWithDiacriticsIntact() {
        let pbName = NSPasteboard.Name("wurda-test-\(UUID().uuidString)")
        let pb = NSPasteboard(name: pbName)
        defer { pb.releaseGlobally() }

        let sample = "\u{16BA}\u{16A2}\u{16B1}\u{16BE}\u{16A8} \u{00B7} hurn\u{0105} \u{00B7} \u{00FE}eubaz"
        MacClipboard.copy(sample, to: pb)
        XCTAssertEqual(pb.string(forType: .string), sample)
    }

    func testMacCarvedInRunesLoadsFeaturedAndAll278Inscriptions() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let bundle = await service.startupBundle()
        let byID = Dictionary(uniqueKeysWithValues: bundle.wordIndex.entries.map { ($0.id, $0) })

        for featured in ProtoGermanicConfig.current.carvedInRunes {
            XCTAssertNotNil(byID[featured.entryId], "Missing featured entry \(featured.entryId)")
        }

        let result = try await service.inscriptions()
        XCTAssertEqual(result.inscriptions.count, 278)
        XCTAssertTrue(result.inscriptions.contains { $0.signum == "DR 12" })
    }

    @MainActor
    func testMacWordsTableDeterministicLetterJumpsAcrossAll5764WordsAfterFastScrollAndFilter() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let bundle = await service.startupBundle()
        let sections = WordIndexBrowsing.sections(from: bundle.wordIndex.entries, filter: .all, alphabet: ProtoGermanicConfig.current.alphabetConfig)
        XCTAssertEqual(bundle.wordIndex.count, 5764)

        let controller = MacWordsTableController(
            onVisibleLetterChange: { _ in },
            onSelectEntry: { _ in }
        )
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 700),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        controller.scrollView.frame = NSRect(x: 0, y: 0, width: 320, height: 700)
        window.contentView = controller.scrollView

        controller.updateData(sections: sections, filterKey: WordIndexBrowsing.KindFilter.all.rawValue)
        controller.tableView.layoutSubtreeIfNeeded()

        // Simulate fast scroll to bottom.
        let maxY = max(0, controller.tableView.bounds.height - controller.scrollView.contentView.bounds.height)
        controller.scrollView.contentView.scroll(to: NSPoint(x: 0, y: maxY))
        controller.scrollView.reflectScrolledClipView(controller.scrollView.contentView)
        controller.tableView.layoutSubtreeIfNeeded()

        // Jump to every letter forward and backward.
        let letters = sections.map(\.letter)
        for letter in letters + letters.reversed() {
            controller.jumpToLetter(letter)
            guard let headerRow = controller.headerRowByLetter[letter] else {
                XCTFail("Missing header row for \(letter)")
                continue
            }
            let headerRect = controller.tableView.rect(ofRow: headerRow)
            let clipY = controller.scrollView.contentView.bounds.minY
            let maxScrollY = max(0, controller.tableView.bounds.height - controller.scrollView.contentView.bounds.height)
            let expectedY = min(max(0, headerRect.minY), maxScrollY)
            XCTAssertLessThanOrEqual(
                abs(clipY - expectedY),
                2.0,
                "Letter \(letter) header drifted: clipY=\(clipY) expected=\(expectedY)"
            )
        }

        // Apply Verbs filter and jump to thorn, w, and a.
        let verbSections = WordIndexBrowsing.sections(from: bundle.wordIndex.entries, filter: .verb, alphabet: ProtoGermanicConfig.current.alphabetConfig)
        controller.updateData(sections: verbSections, filterKey: WordIndexBrowsing.KindFilter.verb.rawValue)
        controller.tableView.layoutSubtreeIfNeeded()

        for letter in ["\u{00FE}", "w", "a"] {
            if let headerRow = controller.headerRowByLetter[letter] {
                controller.jumpToLetter(letter)
                let headerRect = controller.tableView.rect(ofRow: headerRow)
                let clipY = controller.scrollView.contentView.bounds.minY
                let maxScrollY = max(0, controller.tableView.bounds.height - controller.scrollView.contentView.bounds.height)
                let expectedY = min(max(0, headerRect.minY), maxScrollY)
                XCTAssertLessThanOrEqual(
                    abs(clipY - expectedY),
                    2.0,
                    "Filtered verb letter \(letter) drifted: clipY=\(clipY) expected=\(expectedY)"
                )
            }
        }

        // Selecting a row must never move the list.
        controller.jumpToLetter("h")
        let beforeY = controller.scrollView.contentView.bounds.minY
        controller.updateSelection(selectedEntryID: "gem-pro/hurna-1", keyboardFocusedEntryID: "gem-pro/hurna-1")
        let afterY = controller.scrollView.contentView.bounds.minY
        XCTAssertLessThanOrEqual(abs(afterY - beforeY), 0.5, "Selecting a word must not scroll the list")

        // Externally revealing a word scrolls the list to it, centers it, highlights it, and reports its letter.
        controller.updateData(sections: sections, filterKey: WordIndexBrowsing.KindFilter.all.rawValue)
        controller.tableView.layoutSubtreeIfNeeded()
        var reportedLetters: [String] = []
        controller.onVisibleLetterChange = { reportedLetters.append($0) }
        controller.jumpToLetter("a")
        controller.updateSelection(selectedEntryID: "gem-pro/hurna-1", keyboardFocusedEntryID: "gem-pro/hurna-1")
        controller.revealEntry("gem-pro/hurna-1", centered: true)
        controller.tableView.layoutSubtreeIfNeeded()
        await Task.yield()

        let hurnaRow = try XCTUnwrap(controller.rowByEntryID["gem-pro/hurna-1"])
        let hurnaRect = controller.tableView.rect(ofRow: hurnaRow)
        let visibleBounds = controller.scrollView.contentView.bounds
        XCTAssertTrue(
            visibleBounds.contains(NSPoint(x: visibleBounds.midX, y: hurnaRect.midY)),
            "Expected hurna row \(hurnaRect) to be visible inside \(visibleBounds)"
        )
        XCTAssertEqual(controller.selectedEntryID, "gem-pro/hurna-1")
        XCTAssertEqual(reportedLetters.last, "h")

        // Resizing the list column after an external reveal must keep the word centered.
        window.setContentSize(NSSize(width: 280, height: 700))
        controller.scrollView.frame = NSRect(x: 0, y: 0, width: 280, height: 700)
        controller.tableView.layoutSubtreeIfNeeded()
        controller.revealEntry("gem-pro/hurna-1", centered: true)
        controller.tableView.layoutSubtreeIfNeeded()

        window.setContentSize(NSSize(width: 396, height: 764))
        controller.scrollView.frame = NSRect(x: 0, y: 0, width: 396, height: 764)
        controller.tableView.layoutSubtreeIfNeeded()
        await Task.yield()

        let resizedRect = controller.tableView.rect(ofRow: hurnaRow)
        let resizedBounds = controller.scrollView.contentView.bounds
        XCTAssertTrue(
            resizedBounds.contains(NSPoint(x: resizedBounds.midX, y: resizedRect.midY)),
            "Expected hurna row \(resizedRect) to stay visible after resize inside \(resizedBounds)"
        )
        XCTAssertLessThanOrEqual(
            abs(resizedRect.midY - resizedBounds.midY),
            120.0,
            "Expected hurna row \(resizedRect) to stay near center after resize inside \(resizedBounds)"
        )
        XCTAssertEqual(controller.selectedEntryID, "gem-pro/hurna-1")
    }
}

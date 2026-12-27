import WurdaDictionaryCore
import XCTest
#if os(iOS)
@testable import ProtoGermanicDictionary
#elseif os(macOS)
@testable import ProtoGermanicDictionaryMac
#elseif os(watchOS)
@testable import ProtoGermanicDictionaryWatch
#endif

final class WordsNavigationStateTests: XCTestCase {
    func testWordPageLayoutUsesTwoColumnsOnlyWhenAllowedWideNotAXAndHasLeftCards() {
        XCTAssertTrue(WordPageLayout.usesTwoColumns(
            availableWidth: 700,
            allowTwoColumns: true,
            isAccessibilitySize: false,
            hasLeftColumnCards: true
        ))
        XCTAssertTrue(WordPageLayout.usesTwoColumns(
            availableWidth: 960,
            allowTwoColumns: true,
            isAccessibilitySize: false,
            hasLeftColumnCards: true
        ))
        // iPhone / disallowed always single column
        XCTAssertFalse(WordPageLayout.usesTwoColumns(
            availableWidth: 960,
            allowTwoColumns: false,
            isAccessibilitySize: false,
            hasLeftColumnCards: true
        ))
        // Narrow pane falls back to single column
        XCTAssertFalse(WordPageLayout.usesTwoColumns(
            availableWidth: 699,
            allowTwoColumns: true,
            isAccessibilitySize: false,
            hasLeftColumnCards: true
        ))
        // Accessibility Dynamic Type falls back to single column
        XCTAssertFalse(WordPageLayout.usesTwoColumns(
            availableWidth: 1024,
            allowTwoColumns: true,
            isAccessibilitySize: true,
            hasLeftColumnCards: true
        ))
        // Entry with no runes and no forms stays single column
        XCTAssertFalse(WordPageLayout.usesTwoColumns(
            availableWidth: 1024,
            allowTwoColumns: true,
            isAccessibilitySize: false,
            hasLeftColumnCards: false
        ))
    }

    func testWordsSplitBridgePreservesSelectedWordAndStackAcrossTransitions() {
        var bridge = WordsSplitBridge()
        // Nothing chosen yet -> compact stays on Words list
        bridge.transitionToCompact(defaultWordID: "gem-pro/hurna-1")
        XCTAssertTrue(bridge.compactPath.isEmpty)

        // Open word + pushed inscription -> compact preserves both
        let desc = DescendantsRoute(entryID: "gem-pro/hurna-1", lemma: "hurną", gloss: "horn", attested: true)
        bridge.selectedWordID = "gem-pro/hurna-1"
        bridge.detailPath = [.inscription("dr-12"), .descendants(desc)]
        bridge.transitionToCompact(defaultWordID: "gem-pro/hrabnaz-1")
        XCTAssertEqual(bridge.compactPath, [.word("gem-pro/hurna-1"), .inscription("dr-12"), .descendants(desc)])

        // Resize back to regular lifts opened word and preserves sub-routes
        bridge.selectedWordID = nil
        bridge.detailPath = []
        bridge.transitionToRegular()
        XCTAssertEqual(bridge.selectedWordID, "gem-pro/hurna-1")
        XCTAssertEqual(bridge.detailPath, [.inscription("dr-12"), .descendants(desc)])

        // Detail route pushed without selecting a list row falls back to default WOTD in compact
        var defaultBridge = WordsSplitBridge(selectedWordID: nil, detailPath: [.inscription("dr-12")])
        defaultBridge.transitionToCompact(defaultWordID: "gem-pro/hrabnaz-1")
        XCTAssertEqual(defaultBridge.compactPath, [.word("gem-pro/hrabnaz-1"), .inscription("dr-12")])

        // Popping back to list in compact clears stale selection when widening back to regular
        var poppedBridge = WordsSplitBridge(selectedWordID: "gem-pro/hurna-1", detailPath: [], compactPath: [])
        poppedBridge.transitionToRegular()
        XCTAssertNil(poppedBridge.selectedWordID)
        XCTAssertTrue(poppedBridge.detailPath.isEmpty)
    }

    func testWordsKeyboardShortcutGatingRequiresRegularPadAtRoot() {
        XCTAssertTrue(WordsKeyboardNavigator.areListShortcutsEnabled(isRegularPad: true, detailPathIsEmpty: true))
        XCTAssertFalse(WordsKeyboardNavigator.areListShortcutsEnabled(isRegularPad: false, detailPathIsEmpty: true))
        XCTAssertFalse(WordsKeyboardNavigator.areListShortcutsEnabled(isRegularPad: true, detailPathIsEmpty: false))
        XCTAssertFalse(WordsKeyboardNavigator.areListShortcutsEnabled(isRegularPad: false, detailPathIsEmpty: false))
    }

    func testWordsKeyboardNavigatorStepsAndClamps() {
        let ids = ["a", "b", "c"]
        XCTAssertNil(WordsKeyboardNavigator.nextID(current: nil, in: [], delta: 1))
        XCTAssertEqual(WordsKeyboardNavigator.nextID(current: nil, in: ids, delta: 1), "a")
        XCTAssertEqual(WordsKeyboardNavigator.nextID(current: nil, in: ids, delta: -1), "c")
        XCTAssertEqual(WordsKeyboardNavigator.nextID(current: "a", in: ids, delta: 1), "b")
        XCTAssertEqual(WordsKeyboardNavigator.nextID(current: "a", in: ids, delta: -1), "a")
        XCTAssertEqual(WordsKeyboardNavigator.nextID(current: "c", in: ids, delta: 1), "c")
        XCTAssertEqual(WordsKeyboardNavigator.nextID(current: "c", in: ids, delta: -1), "b")
        XCTAssertEqual(WordsKeyboardNavigator.nextID(current: "missing", in: ids, delta: 1), "a")
    }

    func testWordOfTheDayIsAvailableForDefaultSplitDetail() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let bundle = await service.startupBundle()
        let wotd = FeaturedContent.pickWordOfTheDay(from: bundle.wordIndex, config: ProtoGermanicConfig.current)
        XCTAssertNotNil(wotd)
        XCTAssertFalse(wotd?.id.isEmpty ?? true)
    }
}

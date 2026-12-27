import Foundation
import Wurda
import WurdaDictionaryCore
import WurdaDictionaryMac
import XCTest
@testable import ProtoGermanicDictionaryMac

final class MacToolsTests: XCTestCase {
    func testCrossPlatformWebExportImportRoundTrip() throws {
        // Simulated wurda-web v1 export payload containing saved words and a mixed draft.
        let webExportJSON = """
        {
          "format": "wurda-web-export",
          "version": 1,
          "exportedAt": "2026-12-20T12:00:00.000Z",
          "savedWords": [
            { "entryId": "gem-pro/hurna-1", "savedAt": "2026-12-19T10:00:00.000Z" },
            { "entryId": "gem-pro/wulfaz-1", "savedAt": "2026-12-19T10:05:00.000Z" }
          ],
          "drafts": [
            {
              "id": "draft-web-1",
              "name": "Horn phrase",
              "separator": "single-dot",
              "createdAt": "2026-12-19T11:00:00.000Z",
              "updatedAt": "2026-12-19T11:05:00.000Z",
              "items": [
                {
                  "id": "item-1",
                  "kind": "entry",
                  "entryId": "gem-pro/hurna-1",
                  "form": "hurna",
                  "slot": "headword",
                  "lineBreakAfter": false
                },
                {
                  "id": "item-2",
                  "kind": "free",
                  "text": "ek",
                  "lineBreakAfter": true
                }
              ]
            }
          ]
        }
        """.data(using: .utf8)!

        let existingWords = [SavedWordRecord(entryId: "gem-pro/hurna-1", savedAt: "2026-12-18T09:00:00.000Z")]
        let existingDrafts = [DraftRecord(id: "draft-local-1", name: "Existing")]

        // First import adds wulfaz and draft-web-1, skips duplicate hurna-1, keeps existing local draft.
        let firstOutcome = SavedDataStore.parseAndMergeImport(
            rawData: webExportJSON,
            currentWords: existingWords,
            currentDrafts: existingDrafts
        )
        guard case .success(let mergedWords, let mergedDrafts, let summary) = firstOutcome else {
            return XCTFail("Expected successful import, got \(firstOutcome)")
        }
        XCTAssertEqual(summary.addedWords, 1)
        XCTAssertEqual(summary.skippedWords, 1)
        XCTAssertEqual(summary.addedDrafts, 1)
        XCTAssertEqual(summary.skippedDrafts, 0)
        XCTAssertEqual(mergedWords.map(\.entryId), ["gem-pro/hurna-1", "gem-pro/wulfaz-1"])
        XCTAssertEqual(mergedDrafts.map(\.id), ["draft-local-1", "draft-web-1"])

        // Re-export and import again: adds 0, skips all, deletes nothing.
        let reExported = try SavedDataStore.serializeExport(savedWords: mergedWords, drafts: mergedDrafts)
        let secondOutcome = SavedDataStore.parseAndMergeImport(
            rawData: reExported,
            currentWords: mergedWords,
            currentDrafts: mergedDrafts
        )
        guard case .success(let afterWords, let afterDrafts, let secondSummary) = secondOutcome else {
            return XCTFail("Expected successful round-trip import, got \(secondOutcome)")
        }
        XCTAssertEqual(secondSummary.addedWords, 0)
        XCTAssertEqual(secondSummary.skippedWords, 2)
        XCTAssertEqual(secondSummary.addedDrafts, 0)
        XCTAssertEqual(secondSummary.skippedDrafts, 2)
        XCTAssertEqual(afterWords, mergedWords)
        XCTAssertEqual(afterDrafts, mergedDrafts)

        // Broken file changes nothing.
        let brokenOutcome = SavedDataStore.parseAndMergeImport(
            rawData: Data("not json".utf8),
            currentWords: afterWords,
            currentDrafts: afterDrafts
        )
        guard case .failure = brokenOutcome else {
            return XCTFail("Expected failure for malformed JSON")
        }
    }

    @MainActor
    func testRuneImageRendererProducesValidPNG() {
        let payload = MacRuneSharePayload(
            runes: "ᚺᚢᚱᚾᚨ",
            transliteration: "hurna",
            labelKind: "reconstructed",
            scriptName: "Elder Futhark"
        )
        XCTAssertEqual(payload.suggestedFileName, "hurna-runes.png")
        let png = MacRuneImageRenderer.renderPNGData(payload)
        XCTAssertNotNil(png)
        if let png {
            XCTAssertGreaterThan(png.count, 500)
            XCTAssertEqual(Array(png.prefix(8)), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        }
    }

    func testDraftReorderHelper() {
        let items = ["a", "b", "c", "d"]
        XCTAssertEqual(DraftReorderHelper.move(items: items, from: 0, to: 2), ["b", "c", "a", "d"])
        XCTAssertEqual(DraftReorderHelper.move(items: items, from: 3, to: 1), ["a", "d", "b", "c"])
        XCTAssertEqual(DraftReorderHelper.move(items: items, from: 1, to: 1), items)
        XCTAssertEqual(DraftReorderHelper.move(items: items, from: 0, to: 99), items)
    }

    @MainActor
    func testCompareQueueCapsAtEightWords() {
        let defaults = UserDefaults(suiteName: "mac-tools-test-\(UUID().uuidString)")!
        let model = MacAppModel(config: ProtoGermanicConfig.current, defaults: defaults)
        for idx in 1...10 {
            model.addToCompareQueue("gem-pro/word-\(idx)")
        }
        XCTAssertEqual(model.compareQueue.count, 8)
        XCTAssertEqual(model.compareQueue.first, "gem-pro/word-3")
        XCTAssertEqual(model.compareQueue.last, "gem-pro/word-10")
    }

    func testToolsEngineRoundTripOnRealPacks() async throws {
        let service = try await Task.detached(priority: .userInitiated) {
            try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        }.value

        let writeRes = try await service.write(WriteRequest(
            textOrId: "hurną",
            pairing: "gem-pro.elder-futhark",
            separator: .space,
            trace: true
        ))
        XCTAssertEqual(writeRes.text, "ᚺᚢᚱᚾᚨ")
        XCTAssertEqual(writeRes.label.kind, .reconstructed)

        let attRes = try await service.attestations("hurną")
        XCTAssertTrue(attRes.attestations.contains { $0.signum == "DR 12" })

        let readRes = try await service.read(ReadRequest(
            runes: "ᚺᛁᛚᛞᛁᛉ",
            pairing: "gem-pro.elder-futhark",
            maxCandidates: 10
        ))
        XCTAssertFalse(readRes.transliteration.isEmpty)

        let nameRes = try await service.buildName(first: "wulfa", second: "harjaz", female: false)
        XCTAssertFalse(nameRes.runes.text.isEmpty)

        let allitRes = try await service.alliterate(AlliterateRequest(word: "hurną", language: "gem-pro", limit: 10))
        XCTAssertGreaterThan(allitRes.total, 0)

        let rhymeRes = try await service.rhyme(RhymeRequest(word: "hurną", language: "gem-pro", limit: 10))
        XCTAssertGreaterThan(rhymeRes.total, 0)

        let eightIDs = await service.startupBundle().wordIndex.entries.prefix(8).map(\.id)
        let compareRes = try await service.compare(CompareRequest(words: eightIDs, language: "gem-pro"))
        guard case .compared(let payload) = compareRes else {
            return XCTFail("Expected CompareResult.compared for 8 words")
        }
        XCTAssertEqual(payload.words.count, 8)
    }

    @MainActor
    func testMacRunesFontSizingMatchesLargePanelAndShrinksLongWords() {
        let shortSize = MacRunesView.runeFontSize(for: "ᚺᚢᚱᚾᚨ", panelInnerWidth: 880)
        XCTAssertEqual(shortSize, 80, accuracy: 0.1)

        let mediumSize = MacRunesView.runeFontSize(for: "ᚹᚨᛃᚨᛗᛖᚱᛁᛃᚨᛉ", panelInnerWidth: 880)
        XCTAssertEqual(mediumSize, 80, accuracy: 0.1)

        let longUnbroken = String(repeating: "ᚨ", count: 24)
        let longSize = MacRunesView.runeFontSize(for: longUnbroken, panelInnerWidth: 640)
        XCTAssertLessThan(longSize, 45)
        XCTAssertGreaterThanOrEqual(longSize, 32)

        let veryLong = String(repeating: "ᚨ", count: 50)
        let minClamped = MacRunesView.runeFontSize(for: veryLong, panelInnerWidth: 500)
        XCTAssertEqual(minClamped, 32, accuracy: 0.1)
    }
}

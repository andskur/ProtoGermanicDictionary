import Foundation
import WurdaDictionaryCore
import XCTest
#if os(macOS)
@testable import ProtoGermanicDictionaryMac
#elseif os(watchOS)
@testable import ProtoGermanicDictionaryWatch
#else
@testable import ProtoGermanicDictionary
#endif

final class AppConfigTests: XCTestCase {
    func testCurrentConfigProvidesExpectedLanguageScriptAndCredits() {
        let config = ProtoGermanicConfig.current
        XCTAssertEqual(config.appDisplayName, "Proto-Germanic Dictionary")
        XCTAssertEqual(config.languageName, "Proto-Germanic")
        XCTAssertEqual(config.languageCode, "gem-pro")
        XCTAssertEqual(config.scriptName, "Elder Futhark")
        XCTAssertEqual(config.accent, .red)
        XCTAssertEqual(config.lexiconPackPrefixes, ["wurda-lexicon-"])
        XCTAssertEqual(config.inscriptionsPackPrefixes, ["wurda-inscriptions-"])
        XCTAssertEqual(config.wordIndexResourceName, "word-index")
        XCTAssertEqual(config.wordIndexExtension, "json")
        XCTAssertTrue(config.inscriptionsCredit.contains("Scandinavian Runic-text Database"))
        XCTAssertTrue(config.inscriptionsCredit.contains("ODbL"))
        XCTAssertTrue(config.wiktionaryCreditShort.contains("Wiktionary"))
        XCTAssertTrue(config.wiktionaryCreditShort.contains("CC BY-SA 4.0"))
        XCTAssertTrue(config.appLicenseSummary.contains("MPL-2.0"))
        XCTAssertTrue(config.appLicenseSummary.contains("MIT License"))
        XCTAssertFalse(config.appLicenseSummary.contains("wurda-swift, and wurda-design are released under the MIT"))
        XCTAssertEqual(config.fontCredits.count, 5)
        XCTAssertEqual(config.carvedInRunes.count, 7)
        if case .attestedPool(let pos, _) = config.wordOfTheDayStrategy { XCTAssertEqual(pos, ["noun", "adj", "propn", "verb"]) } else { XCTFail() }
        if case .attestedPool(_, let excluded) = config.wordOfTheDayStrategy { XCTAssertEqual(excluded, ["gem-pro/isti-1", "gem-pro/was-1"]) } else { XCTFail() }
        XCTAssertEqual(ProtoGermanicConfig.current.inscriptionsCredit, config.inscriptionsCredit)
        XCTAssertEqual(ProtoGermanicConfig.current.issueReportBaseURLString, config.issueReportBaseURLString)
    }

    func testPrivacyManifestIsBundledInMainBundle() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let data = try Data(contentsOf: url)
        let plist = try XCTUnwrap(
            PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        )
        XCTAssertEqual(plist["NSPrivacyTracking"] as? Bool, false)
        let collected = plist["NSPrivacyCollectedDataTypes"] as? [[String: Any]]
        XCTAssertEqual(collected?.count, 0)
    }

    func testMissingSignatureThrowsClearError() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("wurda-sig-missing-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let badLex = tempDir.appendingPathComponent("wurda-lexicon-test.wpk")
        let badIns = tempDir.appendingPathComponent("wurda-inscriptions-test.wpk")
        try Data("not-a-pack".utf8).write(to: badLex)
        try Data("not-a-pack".utf8).write(to: badIns)

        XCTAssertThrowsError(
            try EngineService.loadFromFiles(
                lexiconURLs: [badLex],
                inscriptionsURLs: [badIns],
                wordIndexURL: nil
            )
        ) { error in
            guard let startupError = error as? PackStartupError else {
                return XCTFail("Expected PackStartupError, got \(error)")
            }
            XCTAssertFalse(startupError.title.isEmpty)
            XCTAssertFalse(startupError.message.isEmpty)
        }
    }

    #if !os(watchOS)
    func testBundledPhotosMatchCountsAndRequiredInscriptions() async throws {
        let store = InscriptionPhotoStore.loadFromBundle(
            subdirectory: ProtoGermanicConfig.current.photosSubdirectory
        )
        let summary = try XCTUnwrap(store.summary)
        XCTAssertEqual(summary.photoCount, 152)
        XCTAssertEqual(summary.inscriptionsWithPhotosCount, 106)
        XCTAssertEqual(summary.linksOnlyCount, 165)
        XCTAssertEqual(store.bundledPhotoIDs.count, 106)
        XCTAssertEqual(store.thumbnailURLs.count, 106)
        XCTAssertEqual(store.defaultThumbnailKinds.count, 278)
        XCTAssertEqual(store.defaultThumbnailKind(for: "n-kj72"), .stone)
        XCTAssertEqual(store.defaultThumbnailKind(for: "dr-13"), .wood)
        XCTAssertEqual(store.defaultThumbnailKind(for: "dr-12"), .metal)
        XCTAssertEqual(store.defaultThumbnailKind(for: "dr-18"), .metal)
        XCTAssertEqual(store.defaultThumbnailKind(for: "g-88"), .other)
        XCTAssertEqual(store.defaultThumbnailKind(for: "unknown-id"), .other)
        XCTAssertEqual(store.defaultThumbnailKinds.values.filter { $0 == .stone }.count, 58)
        XCTAssertEqual(store.defaultThumbnailKinds.values.filter { $0 == .wood }.count, 29)
        XCTAssertEqual(store.defaultThumbnailKinds.values.filter { $0 == .metal }.count, 180)
        XCTAssertEqual(store.defaultThumbnailKinds.values.filter { $0 == .other }.count, 11)
        XCTAssertNotNil(store.thumbnailURL(for: "dr-12"))
        XCTAssertNotNil(store.thumbnailURL(for: "n-kj72"))
        XCTAssertNotNil(store.thumbnailURL(for: "dr-207"))

        if case .photos(let nkj72) = await store.content(for: "n-kj72") {
            XCTAssertEqual(nkj72.count, 3)
        } else {
            XCTFail("Expected 3 photos for n-kj72")
        }

        if case .photos(let dr12) = await store.content(for: "dr-12") {
            XCTAssertEqual(dr12.count, 1)
            XCTAssertEqual(dr12[0].photo.kind, .copy)
            let caption = String(InscriptionPhotoCaptionBuilder.caption(for: dr12[0].photo).characters)
            XCTAssertTrue(caption.contains("Modern copy."))
        } else {
            XCTFail("Expected copy photo for dr-12")
        }

        if case .photos(let dr207) = await store.content(for: "dr-207") {
            XCTAssertEqual(dr207.count, 2)
            for item in dr207 {
                let caption = InscriptionPhotoCaptionBuilder.caption(for: item.photo)
                let links = caption.runs.compactMap(\.link)
                XCTAssertTrue(links.contains(item.photo.licenceURL))
                XCTAssertTrue(links.contains(item.photo.sourceURL))
            }
        } else {
            XCTFail("Expected 2 photos for dr-207")
        }
    }

    @MainActor
    func testBundledMapDataLoadsExpectedCountsAndHidesRunesGroup() async throws {
        let config = ProtoGermanicConfig.current
        XCTAssertEqual(config.mapSubdirectory, "Map")
        XCTAssertEqual(config.mapOutlineCredit, "Map outline: Natural Earth (public domain)")
        XCTAssertTrue(config.mapPlacesCredit.contains("Rundata (ODbL 1.0 / DbCL 1.0)"))
        XCTAssertTrue(config.mapPlacesCredit.contains("Wikidata (CC0)"))
        XCTAssertTrue(config.mapFacetsCredit.contains("RuneS (CC BY-SA 4.0)"))

        let gp = try XCTUnwrap(
            MapDataStore.loadGeometryAndPoints(from: .main, subdirectory: config.mapSubdirectory),
            "Expected bundled outline.json and points.json in Map/"
        )
        let facets = try XCTUnwrap(
            MapDataStore.loadFacets(from: .main, subdirectory: config.mapSubdirectory),
            "Expected bundled facets.json in Map/"
        )
        XCTAssertEqual(facets.entries.count, 278)

        let service = try EngineService.loadFromBundle(config: config)
        let all = try await service.inscriptions().inscriptions
        XCTAssertEqual(all.count, 278)

        let suite = "pgd-map-test-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let browser = InscriptionsBrowserState(config: config, defaults: defaults)
        browser.configure(
            inscriptions: all,
            packGeneration: 0,
            facets: facets,
            photoIDs: [],
            points: gp.points,
            chips: config.inscriptionFilterChips
        )

        XCTAssertEqual(browser.filteredInscriptions.count, 278)
        XCTAssertEqual(browser.pointsByID.count, 249)
        XCTAssertEqual(browser.unmappedInscriptions.count, 29)
        XCTAssertGreaterThan(browser.spots.count, 100)

        // Only Elder Futhark appears in Proto-Germanic, so the Runes group has <= 1 choice and auto-hides.
        let nonZeroRunes = browser.facetCounts.runes.filter { $0.value > 0 }
        XCTAssertLessThanOrEqual(nonZeroRunes.count, 1)
    }
    #endif
}

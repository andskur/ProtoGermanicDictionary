import Foundation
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
        let config = AppConfig.current
        XCTAssertEqual(config.appDisplayName, "Proto-Germanic Dictionary")
        XCTAssertEqual(config.languageName, "Proto-Germanic")
        XCTAssertEqual(config.languageCode, "gem-pro")
        XCTAssertEqual(config.scriptName, "Elder Futhark")
        XCTAssertEqual(config.accentColorAssetName, "AccentColor")
        XCTAssertEqual(config.lexiconPackPrefix, "wurda-lexicon-")
        XCTAssertEqual(config.inscriptionsPackPrefix, "wurda-inscriptions-")
        XCTAssertEqual(config.wordIndexResourceName, "word-index")
        XCTAssertEqual(config.wordIndexExtension, "json")
        XCTAssertTrue(config.inscriptionsCredit.contains("Scandinavian Runic-text Database"))
        XCTAssertTrue(config.inscriptionsCredit.contains("ODbL"))
        XCTAssertTrue(config.wiktionaryCreditShort.contains("Wiktionary"))
        XCTAssertTrue(config.wiktionaryCreditShort.contains("CC BY-SA 4.0"))
        XCTAssertTrue(config.appLicenseSummary.contains("MPL-2.0"))
        XCTAssertTrue(config.appLicenseSummary.contains("MIT License"))
        XCTAssertFalse(config.appLicenseSummary.contains("wurda-swift, and wurda-design are released under the MIT"))
        XCTAssertEqual(config.fontCredits.count, 4)
        XCTAssertEqual(config.carvedInRunes.count, 7)
        XCTAssertEqual(FeaturedContent.wotdAllowedPOS, config.wotdAllowedPOS)
        XCTAssertEqual(FeaturedContent.wotdExcludedIDs, config.wotdExcludedIDs)
        XCTAssertEqual(AppFormatting.rundataCredit, config.inscriptionsCredit)
        XCTAssertEqual(IssueReportURL.baseURLString, config.issueReportBaseURLString)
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
                lexiconURL: badLex,
                inscriptionsURL: badIns,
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
}

import Foundation
import XCTest
@testable import ProtoGermanicDictionaryWatch

final class WatchFoundationTests: XCTestCase {
    func testWatchAppMetadataAndBundledResources() {
        let bundle = Bundle.main
        XCTAssertEqual(bundle.bundleIdentifier, "Andskur.ProtoGermanicDictionary.watchkitapp")
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String, "2.1.0")
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String, "3")
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "WKApplication") as? Bool, true)
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "WKRunsIndependentlyOfCompanionApp") as? Bool, true)
        XCTAssertEqual(
            bundle.object(forInfoDictionaryKey: "WKCompanionAppBundleIdentifier") as? String,
            "Andskur.ProtoGermanicDictionary"
        )
        XCTAssertNotNil(bundle.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        XCTAssertNotNil(bundle.url(forResource: "word-index", withExtension: "json", subdirectory: "Packs"))
        let wpks = bundle.urls(forResourcesWithExtension: "wpk", subdirectory: "Packs") ?? []
        let sigs = bundle.urls(forResourcesWithExtension: "minisig", subdirectory: "Packs") ?? []
        XCTAssertGreaterThanOrEqual(wpks.count, 2)
        XCTAssertGreaterThanOrEqual(sigs.count, 2)
    }
}

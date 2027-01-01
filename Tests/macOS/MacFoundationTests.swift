import Foundation
import WurdaDictionaryCore
import WurdaDictionaryMac
import XCTest
@testable import ProtoGermanicDictionaryMac

final class MacFoundationTests: XCTestCase {
    func testMacAppMetadataAndBundledResources() {
        let bundle = Bundle.main
        XCTAssertEqual(bundle.bundleIdentifier, "Andskur.ProtoGermanicDictionary")
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, "Proto-Germanic Dictionary")
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String, "2.4.0")
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String, "13")
        XCTAssertNotNil(bundle.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        XCTAssertNotNil(bundle.url(forResource: "word-index", withExtension: "json", subdirectory: "Packs"))
        XCTAssertNotNil(bundle.url(forResource: "outline", withExtension: "json", subdirectory: "Map"))
        XCTAssertNotNil(bundle.url(forResource: "points", withExtension: "json", subdirectory: "Map"))
        XCTAssertNotNil(bundle.url(forResource: "facets", withExtension: "json", subdirectory: "Map"))
        let wpks = bundle.urls(forResourcesWithExtension: "wpk", subdirectory: "Packs") ?? []
        let sigs = bundle.urls(forResourcesWithExtension: "minisig", subdirectory: "Packs") ?? []
        XCTAssertGreaterThanOrEqual(wpks.count, 2)
        XCTAssertGreaterThanOrEqual(sigs.count, 2)
    }
}

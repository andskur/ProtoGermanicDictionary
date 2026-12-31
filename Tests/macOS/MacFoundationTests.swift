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
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String, "2.3.1")
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String, "11")
        XCTAssertNotNil(bundle.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        XCTAssertNotNil(bundle.url(forResource: "word-index", withExtension: "json", subdirectory: "Packs"))
        let wpks = bundle.urls(forResourcesWithExtension: "wpk", subdirectory: "Packs") ?? []
        let sigs = bundle.urls(forResourcesWithExtension: "minisig", subdirectory: "Packs") ?? []
        XCTAssertGreaterThanOrEqual(wpks.count, 2)
        XCTAssertGreaterThanOrEqual(sigs.count, 2)
    }
}

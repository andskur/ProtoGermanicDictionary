import Foundation
import UIKit
import WurdaDictionaryCore
import WurdaDictionaryWatch
import XCTest
@testable import ProtoGermanicDictionaryWatch

final class WatchFoundationTests: XCTestCase {
    func testWatchAppMetadataAndBundledResources() {
        let bundle = Bundle.main
        XCTAssertEqual(bundle.bundleIdentifier, "Andskur.ProtoGermanicDictionary.watchkitapp")
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String, "2.3.1")
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String, "10")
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
        XCTAssertNil(bundle.url(forResource: "photos", withExtension: "json", subdirectory: "Photos"))
        if let resURL = bundle.resourceURL {
            XCTAssertFalse(FileManager.default.fileExists(atPath: resURL.appendingPathComponent("Photos").path))
        }
    }

    func testWatchAccentColorMatchesLightDarkThemeToken() throws {
        let accent = try XCTUnwrap(UIColor(named: "AccentColor"))
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        XCTAssertTrue(accent.getRed(&r, green: &g, blue: &b, alpha: &a))
        XCTAssertGreaterThan(r, 0.80, "Watch AccentColor red should match #E08A72, got \(r)")
        XCTAssertGreaterThan(g, 0.48, "Watch AccentColor green should match #E08A72, got \(g)")
        XCTAssertGreaterThan(b, 0.40, "Watch AccentColor blue should match #E08A72, got \(b)")
    }
}

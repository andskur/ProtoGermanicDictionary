//
//  WiktionaryAttributionTests.swift
//  ProtoGermanicDictionaryTests
//
//  Created by Andrey Skurlatov on 17/12/2026.
//

import XCTest
@testable import ProtoGermanicDictionary

final class WiktionaryAttributionTests: XCTestCase {
    func testAttributionURLs() {
        XCTAssertEqual(WiktionaryAttribution.sourceURL.absoluteString, "https://en.wiktionary.org/")
        XCTAssertEqual(WiktionaryAttribution.licenseURL.absoluteString, "https://creativecommons.org/licenses/by-sa/4.0/")
    }

    func testEntryNoticeAttributedStringUsesEntryURLWhenProvided() {
        let entryURL = URL(string: "https://en.wiktionary.org/wiki/Reconstruction:Proto-Germanic/dagaz")!
        let attributed = WiktionaryAttribution.entryNoticeAttributedString(entryURL: entryURL)

        let plainText = String(attributed.characters)
        XCTAssertTrue(plainText.contains("Wiktionary"))
        XCTAssertTrue(plainText.contains("CC BY-SA 4.0"))

        let links = attributed.runs.compactMap { run -> (String, URL)? in
            guard let link = run.link else { return nil }
            let text = String(attributed.characters[run.range])
            return (text, link)
        }

        XCTAssertEqual(links.count, 2)
        XCTAssertEqual(links[0].0, "Wiktionary")
        XCTAssertEqual(links[0].1, entryURL)
        XCTAssertEqual(links[1].0, "CC BY-SA 4.0")
        XCTAssertEqual(links[1].1, WiktionaryAttribution.licenseURL)
    }

    func testEntryNoticeAttributedStringFallsBackToWiktionaryRootURL() {
        let attributed = WiktionaryAttribution.entryNoticeAttributedString(entryURL: nil)

        let links = attributed.runs.compactMap { run -> (String, URL)? in
            guard let link = run.link else { return nil }
            let text = String(attributed.characters[run.range])
            return (text, link)
        }

        XCTAssertEqual(links.count, 2)
        XCTAssertEqual(links[0].0, "Wiktionary")
        XCTAssertEqual(links[0].1, WiktionaryAttribution.sourceURL)
        XCTAssertEqual(links[1].0, "CC BY-SA 4.0")
        XCTAssertEqual(links[1].1, WiktionaryAttribution.licenseURL)
    }

    func testAboutSummaryMentionsWiktionaryAndLicense() {
        XCTAssertTrue(WiktionaryAttribution.aboutSummary.contains("Wiktionary"))
        XCTAssertTrue(WiktionaryAttribution.aboutSummary.contains("CC BY-SA 4.0"))
        XCTAssertTrue(WiktionaryAttribution.aboutSummary.contains("Creative Commons Attribution-ShareAlike 4.0 International License"))
    }
}

//
//  WiktionaryAttribution.swift
//  ProtoGermanicDictionary
//
//  Created by Andrey Skurlatov on 17/12/2026.
//

import Foundation

/// Shared attribution and licence metadata for dictionary content sourced from Wiktionary.
enum WiktionaryAttribution {
    static let sourceName = "Wiktionary"
    static let sourceURL = URL(string: "https://en.wiktionary.org/")!
    static let licenseShortName = "CC BY-SA 4.0"
    static let licenseFullName = "Creative Commons Attribution-ShareAlike 4.0 International License"
    static let licenseURL = URL(string: "https://creativecommons.org/licenses/by-sa/4.0/")!

    static let aboutSummary =
        "Proto-Germanic lemmas, definitions, and grammatical details are sourced from English Wiktionary and its contributors. This content is licensed under the Creative Commons Attribution-ShareAlike 4.0 International License (CC BY-SA 4.0)."

    static let appLicenseSummary =
        "The Proto-Germanic Dictionary app source code is licensed under the MIT License. Dictionary content fetched from Wiktionary remains licensed under CC BY-SA 4.0."

    /// Builds an attributed notice linking to the Wiktionary source and the CC BY-SA 4.0 licence.
    static func entryNoticeAttributedString(entryURL: URL? = nil) -> AttributedString {
        var source = AttributedString(sourceName)
        source.link = entryURL ?? sourceURL

        var license = AttributedString(licenseShortName)
        license.link = licenseURL

        var notice = AttributedString("Content from ")
        notice.append(source)
        notice.append(AttributedString(" is licensed under "))
        notice.append(license)
        notice.append(AttributedString("."))
        return notice
    }
}

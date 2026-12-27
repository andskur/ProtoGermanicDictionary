import Foundation

/// Single configuration source for language name, script name, pack files,
/// accent colour asset, credits, URLs, and featured content IDs.
public struct AppConfig: Sendable, Equatable {
    public struct FontCredit: Sendable, Equatable, Identifiable {
        public var id: String { name }
        public let name: String
        public let copyright: String

        public init(name: String, copyright: String) {
            self.name = name
            self.copyright = copyright
        }
    }

    public struct FeaturedCarvedItem: Identifiable, Sendable, Equatable {
        public var id: String { entryId }
        public let entryId: String
        public let signum: String

        public init(entryId: String, signum: String) {
            self.entryId = entryId
            self.signum = signum
        }
    }

    public let appDisplayName: String
    public let languageName: String
    public let languageCode: String
    public let scriptName: String
    public let orthographyNote: String
    public let packsSubdirectory: String
    public let lexiconPackPrefix: String
    public let inscriptionsPackPrefix: String
    public let wordIndexResourceName: String
    public let wordIndexExtension: String
    public let accentColorAssetName: String

    // Credits and licences
    public let inscriptionsCredit: String
    public let licencesSubtitle: String
    public let wiktionaryCreditShort: String
    public let wiktionaryCreditFull: String
    public let wiktionaryLicenseName: String
    public let inscriptionsLicenseName: String
    public let appLicenseSummary: String
    public let fontCredits: [FontCredit]

    // Links
    public let issueReportBaseURLString: String
    public let dataReleasesURL: URL
    public let wiktionaryLicenseURL: URL
    public let inscriptionsLicenseURL: URL
    public let inscriptionsSourceURL: URL
    public let silOFLLicenseURL: URL
    public let appSourceURL: URL

    // Featured content
    public let wotdAllowedPOS: Set<String>
    public let wotdExcludedIDs: Set<String>
    public let carvedInRunes: [FeaturedCarvedItem]

    public static let current = AppConfig.protoGermanic

    public static let protoGermanic = AppConfig(
        appDisplayName: "Proto-Germanic Dictionary",
        languageName: "Proto-Germanic",
        languageCode: "gem-pro",
        scriptName: "Elder Futhark",
        orthographyNote: "Proto-Germanic in Elder Futhark, a convention based on inscriptions of the 2nd to 5th century.",
        packsSubdirectory: "Packs",
        lexiconPackPrefix: "wurda-lexicon-",
        inscriptionsPackPrefix: "wurda-inscriptions-",
        wordIndexResourceName: "word-index",
        wordIndexExtension: "json",
        accentColorAssetName: "AccentColor",
        inscriptionsCredit: "Based on the Scandinavian Runic-text Database, Uppsala University (ODbL)",
        licencesSubtitle: "Wiktionary (CC BY-SA 4.0) and Rundata (ODbL)",
        wiktionaryCreditShort: "Dictionary data: Wiktionary via kaikki.org (CC BY-SA 4.0).",
        wiktionaryCreditFull: "Dictionary data: English Wiktionary contributors via kaikki.org (wiktextract; Tatu Ylonen, LREC 2022) and Wurda contributors, licensed under CC BY-SA 4.0.",
        wiktionaryLicenseName: "CC BY-SA 4.0",
        inscriptionsLicenseName: "ODbL 1.0",
        appLicenseSummary: "Proto-Germanic Dictionary and wurda-design are released under the MIT License. wurda-swift is released under the Mozilla Public License 2.0 (MPL-2.0).",
        fontCredits: [
            FontCredit(name: "Inter v4.1", copyright: "Copyright (c) 2016 The Inter Project Authors."),
            FontCredit(name: "Source Serif 4 (4.005R)", copyright: "Copyright 2014 - 2023 Adobe, with Reserved Font Name 'Source'."),
            FontCredit(name: "Noto Sans Runic v2.002", copyright: "Copyright 2022 The Noto Project Authors."),
            FontCredit(name: "Noto Sans Gothic v2.001", copyright: "Copyright 2022 The Noto Project Authors."),
        ],
        issueReportBaseURLString: "https://github.com/andskur/wurda-lexicon-data/issues/new",
        dataReleasesURL: URL(string: "https://github.com/andskur/wurda-lexicon-data/releases")!,
        wiktionaryLicenseURL: URL(string: "https://creativecommons.org/licenses/by-sa/4.0/")!,
        inscriptionsLicenseURL: URL(string: "https://opendatacommons.org/licenses/odbl/1-0/")!,
        inscriptionsSourceURL: URL(string: "https://www.nordiska.uu.se/forskn/samnord.htm")!,
        silOFLLicenseURL: URL(string: "https://scripts.sil.org/OFL")!,
        appSourceURL: URL(string: "https://github.com/andskur/ProtoGermanicDictionary")!,
        wotdAllowedPOS: ["noun", "adj", "propn", "verb"],
        wotdExcludedIDs: ["gem-pro/isti-1", "gem-pro/was-1"],
        carvedInRunes: [
            FeaturedCarvedItem(entryId: "gem-pro/hrabnaz-1", signum: "Vr 1"),
            FeaturedCarvedItem(entryId: "gem-pro/hurna-1", signum: "DR 12"),
            FeaturedCarvedItem(entryId: "gem-pro/swester-1", signum: "N KJ76"),
            FeaturedCarvedItem(entryId: "gem-pro/mekijaz-1", signum: "DR 205"),
            FeaturedCarvedItem(entryId: "gem-pro/harjaz-1", signum: "DR 207"),
            FeaturedCarvedItem(entryId: "gem-pro/laukaz-1", signum: "N KJ37"),
            FeaturedCarvedItem(entryId: "gem-pro/alu-1", signum: "N KJ57"),
        ]
    )
}

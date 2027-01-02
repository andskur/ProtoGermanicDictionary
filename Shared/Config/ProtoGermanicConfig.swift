import Foundation
import WurdaDesign
import WurdaDictionaryCore

enum ProtoGermanicConfig {
    static let current = AppConfig(
        appDisplayName: "Proto-Germanic Dictionary",
        languageName: "Proto-Germanic",
        languageCode: "gem-pro",
        defaultPairingId: "gem-pro.elder-futhark",
        scriptName: "Elder Futhark",
        orthographyNote: "Proto-Germanic in Elder Futhark, a convention based on inscriptions of the 2nd to 5th century.",
        packsSubdirectory: "Packs",
        photosSubdirectory: "Photos",
        mapSubdirectory: "Map",
        lexiconPackPrefixes: ["wurda-lexicon-"],
        inscriptionsPackPrefixes: ["wurda-inscriptions-"],
        wordIndexResourceName: "word-index",
        wordIndexExtension: "json",
        accent: .red,
        iosTabs: [.words, .runes, .verse, .saved, .more],
        macSidebarGroups: [
            MacSidebarGroupConfig(title: "Dictionary", items: [.words, .wordOfTheDay, .carvedInRunes]),
            MacSidebarGroupConfig(title: "Tools", items: [.runes, .names, .verse]),
            MacSidebarGroupConfig(title: "Library", items: [.savedWords, .compare, .drafts]),
        ],
        showNameBuilder: true,
        alphabetConfig: .protoGermanic,
        wordRowBadgeMode: .attestationStatus,
        showCarvedFilter: false,
        treatUnknownPOSAsAffixOnlyWithHyphen: false,
        wordOfTheDayStrategy: .attestedPool(
            allowedPOS: ["noun", "adj", "propn", "verb"],
            excludedIDs: ["gem-pro/isti-1", "gem-pro/was-1"]
        ),
        carvedInRunes: [
            AppConfig.FeaturedCarvedItem(entryId: "gem-pro/hrabnaz-1", signum: "Vr 1"),
            AppConfig.FeaturedCarvedItem(entryId: "gem-pro/hurna-1", signum: "DR 12"),
            AppConfig.FeaturedCarvedItem(entryId: "gem-pro/swester-1", signum: "N KJ76"),
            AppConfig.FeaturedCarvedItem(entryId: "gem-pro/mekijaz-1", signum: "DR 205"),
            AppConfig.FeaturedCarvedItem(entryId: "gem-pro/harjaz-1", signum: "DR 207"),
            AppConfig.FeaturedCarvedItem(entryId: "gem-pro/laukaz-1", signum: "N KJ37"),
            AppConfig.FeaturedCarvedItem(entryId: "gem-pro/alu-1", signum: "N KJ57"),
        ],
        savedDataFileName: "wurda-saved-v1.json",
        syncStateFileName: "wurda-saved-sync-v1.json",
        settingsKeyPrefix: "",
        inscriptionsCredit: "Based on the Scandinavian Runic-text Database, Uppsala University (ODbL)",
        licencesSubtitle: "Wiktionary (CC BY-SA 4.0) and Rundata (ODbL)",
        wiktionaryCreditShort: "Dictionary data: Wiktionary via kaikki.org (CC BY-SA 4.0).",
        wiktionaryCreditFull: "Dictionary data: English Wiktionary contributors via kaikki.org (wiktextract; Tatu Ylonen, LREC 2022) and Wurda contributors, licensed under CC BY-SA 4.0.",
        wiktionaryLicenseName: "CC BY-SA 4.0",
        inscriptionsLicenseName: "ODbL 1.0",
        photosCredit: AppConfig.PhotosCredit(
            summary: "All bundled photos, drawings, and list thumbnails are stored offline inside this app on iPhone, iPad, and Mac. No photos are loaded from a network. Each picture is in the public domain or under a Creative Commons licence, and its page lists the creator, licence, changes, and source.",
            collectionTitle: "Inscription photo collection (photos-2026.12.28-2)",
            collectionURL: URL(string: "https://github.com/wurdanet/wurda-inscriptions/releases/tag/photos-2026.12.28-2")!,
            sources: [
                AppConfig.PhotosCredit.SourceLink(name: "National Museum of Denmark (Nationalmuseet)", url: URL(string: "https://samlinger.natmus.dk/")!),
                AppConfig.PhotosCredit.SourceLink(name: "Swedish National Heritage Board (Riksantikvarieämbetet)", url: URL(string: "https://pub.raa.se/")!),
                AppConfig.PhotosCredit.SourceLink(name: "Swedish History Museum (Historiska museet)", url: URL(string: "https://samlingar.shm.se/")!),
                AppConfig.PhotosCredit.SourceLink(name: "Wikimedia Commons", url: URL(string: "https://commons.wikimedia.org/")!),
            ]
        ),
        appLicenseSummary: "Proto-Germanic Dictionary, wurda-dictionary-ui, and wurda-design are released under the MIT License. wurda-swift is released under the Mozilla Public License 2.0 (MPL-2.0).",
        fontCredits: [
            AppConfig.FontCredit(name: "Wurda Runes", copyright: "Copyright (c) Wurda contributors (MIT License).", licenseName: "MIT License"),
            AppConfig.FontCredit(name: "Inter v4.1", copyright: "Copyright (c) 2016 The Inter Project Authors."),
            AppConfig.FontCredit(name: "Source Serif 4 (4.005R)", copyright: "Copyright 2014 - 2023 Adobe, with Reserved Font Name 'Source'."),
            AppConfig.FontCredit(name: "Noto Sans Runic v2.002", copyright: "Copyright 2022 The Noto Project Authors."),
            AppConfig.FontCredit(name: "Noto Sans Gothic v2.001", copyright: "Copyright 2022 The Noto Project Authors."),
        ],
        issueReportBaseURLString: "https://github.com/wurdanet/wurda-lexicon-data/issues/new",
        dataReleasesURL: URL(string: "https://github.com/wurdanet/wurda-lexicon-data/releases")!,
        wiktionaryLicenseURL: URL(string: "https://creativecommons.org/licenses/by-sa/4.0/")!,
        inscriptionsLicenseURL: URL(string: "https://opendatacommons.org/licenses/odbl/1-0/")!,
        inscriptionsSourceURL: URL(string: "https://www.nordiska.uu.se/forskn/samnord.htm")!,
        silOFLLicenseURL: URL(string: "https://scripts.sil.org/OFL")!,
        appSourceURL: URL(string: "https://github.com/wurdanet/ProtoGermanicDictionary")!
    )
}

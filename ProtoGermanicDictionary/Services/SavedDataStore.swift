import Foundation
import Wurda

// Web-compatible saved words, drafts, and export/import models matching
// `wurda-web/src/lib/exportImport.ts` and `wurda-web/src/lib/draft.ts`.

public struct SavedWordRecord: Codable, Equatable, Identifiable, Sendable {
    public var id: String { entryId }
    public let entryId: String
    public let savedAt: String

    public init(entryId: String, savedAt: String = SavedDataStore.isoNow()) {
        self.entryId = entryId
        self.savedAt = savedAt
    }
}

public enum DraftSeparator: String, Codable, CaseIterable, Identifiable, Sendable {
    case none = "none"
    case space = "space"
    case singleDot = "single-dot"
    case doubleDot = "double-dot"
    case cross = "cross"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .none: return "none"
        case .space: return "space"
        case .singleDot: return "dot"
        case .doubleDot: return "two dots"
        case .cross: return "cross"
        }
    }

    public var displayName: String {
        label.capitalized
    }

    public var runeSeparatorChar: String {
        switch self {
        case .none: return ""
        case .space: return " "
        case .singleDot: return "᛫"
        case .doubleDot: return "᛬"
        case .cross: return "᛭"
        }
    }

    public var sdkSeparator: Separator {
        switch self {
        case .none: return .none
        case .space: return .space
        case .singleDot: return .singleDot
        case .doubleDot: return .doubleDot
        case .cross: return .cross
        }
    }
}

public enum DraftItem: Codable, Equatable, Identifiable, Sendable {
    case entry(id: String, entryId: String, form: String, slot: String?, lineBreakAfter: Bool)
    case free(id: String, text: String, lineBreakAfter: Bool)

    public var id: String {
        switch self {
        case .entry(let id, _, _, _, _), .free(let id, _, _): return id
        }
    }

    public var text: String {
        switch self {
        case .entry(_, _, let form, _, _): return form
        case .free(_, let text, _): return text
        }
    }

    public var lineBreakAfter: Bool {
        switch self {
        case .entry(_, _, _, _, let br), .free(_, _, let br): return br
        }
    }

    public var entryId: String? {
        switch self {
        case .entry(_, let entryId, _, _, _): return entryId
        case .free: return nil
        }
    }

    public var slot: String? {
        switch self {
        case .entry(_, _, _, let slot, _): return slot
        case .free: return nil
        }
    }

    public func withLineBreakAfter(_ value: Bool) -> DraftItem {
        switch self {
        case .entry(let id, let entryId, let form, let slot, _):
            return .entry(id: id, entryId: entryId, form: form, slot: slot, lineBreakAfter: value)
        case .free(let id, let text, _):
            return .free(id: id, text: text, lineBreakAfter: value)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case id, kind, entryId, form, slot, text, lineBreakAfter
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let id = try c.decode(String.self, forKey: .id)
        let kind = try c.decode(String.self, forKey: .kind)
        let lineBreakAfter = try c.decode(Bool.self, forKey: .lineBreakAfter)
        guard !id.isEmpty else {
            throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "Empty draft item id")
        }
        switch kind {
        case "entry":
            let entryId = try c.decode(String.self, forKey: .entryId)
            let form = try c.decode(String.self, forKey: .form)
            let slot = try c.decodeIfPresent(String.self, forKey: .slot)
            guard !entryId.isEmpty, !form.isEmpty else {
                throw DecodingError.dataCorruptedError(forKey: .entryId, in: c, debugDescription: "Empty entryId or form")
            }
            self = .entry(id: id, entryId: entryId, form: form, slot: slot, lineBreakAfter: lineBreakAfter)
        case "free":
            let text = try c.decode(String.self, forKey: .text)
            guard !text.isEmpty else {
                throw DecodingError.dataCorruptedError(forKey: .text, in: c, debugDescription: "Empty free text")
            }
            self = .free(id: id, text: text, lineBreakAfter: lineBreakAfter)
        default:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: c, debugDescription: "Unknown draft item kind: \(kind)")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(lineBreakAfter, forKey: .lineBreakAfter)
        switch self {
        case .entry(_, let entryId, let form, let slot, _):
            try c.encode("entry", forKey: .kind)
            try c.encode(entryId, forKey: .entryId)
            try c.encode(form, forKey: .form)
            try c.encode(slot, forKey: .slot)
        case .free(_, let text, _):
            try c.encode("free", forKey: .kind)
            try c.encode(text, forKey: .text)
        }
    }
}

public struct DraftRecord: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public var name: String
    public var separator: DraftSeparator
    public var items: [DraftItem]
    public let createdAt: String
    public var updatedAt: String

    public init(
        id: String = "draft-\(UUID().uuidString.lowercased())",
        name: String = "",
        separator: DraftSeparator = .space,
        items: [DraftItem] = [],
        createdAt: String = SavedDataStore.isoNow(),
        updatedAt: String = SavedDataStore.isoNow()
    ) {
        self.id = id
        self.name = name
        self.separator = separator
        self.items = items
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct ExportPayload: Codable, Equatable, Sendable {
    public static let expectedFormat = "wurda-web-export"
    public static let expectedVersion = 1
    public static let maxImportBytes = 1024 * 1024
    public static let maxImportWords = 5000
    public static let maxImportDrafts = 500

    public let format: String
    public let version: Int
    public let exportedAt: String
    public let savedWords: [SavedWordRecord]
    public let drafts: [DraftRecord]

    public init(
        savedWords: [SavedWordRecord],
        drafts: [DraftRecord],
        exportedAt: String = SavedDataStore.isoNow()
    ) {
        self.format = Self.expectedFormat
        self.version = Self.expectedVersion
        self.exportedAt = exportedAt
        self.savedWords = savedWords
        self.drafts = drafts
    }
}

public struct ImportSummary: Equatable, Sendable {
    public let addedWords: Int
    public let skippedWords: Int
    public let addedDrafts: Int
    public let skippedDrafts: Int

    public var message: String {
        var parts: [String] = []
        let wordNoun = addedWords == 1 ? "word" : "words"
        let wordSkip = skippedWords > 0 ? " (\(skippedWords) skipped as duplicate)" : ""
        parts.append("Added \(addedWords) \(wordNoun)\(wordSkip)")
        if addedDrafts > 0 || skippedDrafts > 0 {
            let draftNoun = addedDrafts == 1 ? "draft" : "drafts"
            let draftSkip = skippedDrafts > 0 ? " (\(skippedDrafts) skipped as duplicate)" : ""
            parts.append("added \(addedDrafts) \(draftNoun)\(draftSkip)")
        }
        return parts.joined(separator: "; ") + "."
    }
}

public enum ImportOutcome: Equatable, Sendable {
    case success(savedWords: [SavedWordRecord], drafts: [DraftRecord], summary: ImportSummary)
    case failure(String)
}

public enum SavedDataStore {
    public static let fileName = "wurda-saved-v1.json"

    public static func isoNow() -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: Date())
    }

    public static func defaultFileURL(fileManager: FileManager = .default) -> URL? {
        guard let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return appSupport.appendingPathComponent(fileName)
    }

    public struct PersistedState: Codable, Equatable, Sendable {
        public var savedWords: [SavedWordRecord]
        public var drafts: [DraftRecord]

        public init(savedWords: [SavedWordRecord] = [], drafts: [DraftRecord] = []) {
            self.savedWords = savedWords
            self.drafts = drafts
        }
    }

    public static func load(from url: URL? = defaultFileURL()) -> PersistedState {
        guard let url, let data = try? Data(contentsOf: url) else {
            return PersistedState()
        }
        return (try? JSONDecoder().decode(PersistedState.self, from: data)) ?? PersistedState()
    }

    public static func save(_ state: PersistedState, to url: URL? = defaultFileURL()) {
        guard let url else { return }
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(state) else { return }
        try? data.write(to: url, options: .atomic)
    }

    public static func serializeExport(savedWords: [SavedWordRecord], drafts: [DraftRecord]) throws -> Data {
        let payload = ExportPayload(savedWords: savedWords, drafts: drafts)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        var data = try encoder.encode(payload)
        data.append(0x0A)
        return data
    }

    public static func parseAndMergeImport(
        rawData: Data,
        currentWords: [SavedWordRecord],
        currentDrafts: [DraftRecord]
    ) -> ImportOutcome {
        if rawData.count > ExportPayload.maxImportBytes {
            return .failure("This file is too large to import (limit is 1 MB). Nothing was changed.")
        }
        let payload: ExportPayload
        do {
            payload = try JSONDecoder().decode(ExportPayload.self, from: rawData)
        } catch {
            return .failure("Could not read this file as a valid Wurda export. Nothing was changed.")
        }

        guard payload.format == ExportPayload.expectedFormat else {
            return .failure("This file does not look like a Wurda saved words export. Nothing was changed.")
        }
        guard payload.version == ExportPayload.expectedVersion else {
            return .failure("Unsupported export format version (\(payload.version)). Nothing was changed.")
        }
        guard payload.savedWords.count <= ExportPayload.maxImportWords else {
            return .failure("This file contains too many saved words (limit is \(ExportPayload.maxImportWords)). Nothing was changed.")
        }
        guard payload.drafts.count <= ExportPayload.maxImportDrafts else {
            return .failure("This file contains too many drafts (limit is \(ExportPayload.maxImportDrafts)). Nothing was changed.")
        }
        for w in payload.savedWords {
            if w.entryId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || w.savedAt.isEmpty {
                return .failure("The savedWords list in this file is invalid. Nothing was changed.")
            }
        }
        for d in payload.drafts {
            if d.id.isEmpty || d.createdAt.isEmpty || d.updatedAt.isEmpty {
                return .failure("The drafts list in this file is invalid. Nothing was changed.")
            }
        }

        var existingWordIDs = Set(currentWords.map(\.entryId))
        var nextWords = currentWords
        var addedWords = 0
        var skippedWords = 0
        for word in payload.savedWords {
            if existingWordIDs.contains(word.entryId) {
                skippedWords += 1
            } else {
                existingWordIDs.insert(word.entryId)
                nextWords.append(word)
                addedWords += 1
            }
        }

        var existingDraftIDs = Set(currentDrafts.map(\.id))
        var nextDrafts = currentDrafts
        var addedDrafts = 0
        var skippedDrafts = 0
        for draft in payload.drafts {
            if existingDraftIDs.contains(draft.id) {
                skippedDrafts += 1
            } else {
                existingDraftIDs.insert(draft.id)
                nextDrafts.append(draft)
                addedDrafts += 1
            }
        }

        return .success(
            savedWords: nextWords,
            drafts: nextDrafts,
            summary: ImportSummary(
                addedWords: addedWords,
                skippedWords: skippedWords,
                addedDrafts: addedDrafts,
                skippedDrafts: skippedDrafts
            )
        )
    }
}

public enum DraftHelpers {
    /// Counts Elder Futhark / Runic code points (U+16A0..U+16FF), excluding
    /// runic separators (U+16EB, U+16EC, U+16ED), punctuation, and whitespace.
    public static func countRunesWithoutSeparators(_ runesText: String) -> Int {
        var count = 0
        for scalar in runesText.unicodeScalars {
            let v = scalar.value
            if v >= 0x16A0 && v <= 0x16FF && v != 0x16EB && v != 0x16EC && v != 0x16ED {
                count += 1
            }
        }
        return count
    }

    public static func groupIntoLines(_ items: [DraftItem]) -> [[DraftItem]] {
        guard !items.isEmpty else { return [] }
        var lines: [[DraftItem]] = []
        var current: [DraftItem] = []
        for item in items {
            current.append(item)
            if item.lineBreakAfter {
                lines.append(current)
                current = []
            }
        }
        if !current.isEmpty {
            lines.append(current)
        }
        return lines
    }

    public static func transliteration(for items: [DraftItem]) -> String {
        groupIntoLines(items)
            .map { $0.map(\.text).joined(separator: " ") }
            .joined(separator: "\n")
    }

    public struct SharedInscriptionMatch: Identifiable, Equatable, Sendable {
        public var id: String { inscriptionId }
        public let inscriptionId: String
        public let signum: String
        public let matchedWords: [String]
    }

    /// Finds real inscriptions attesting two or more distinct dictionary words
    /// from the draft.
    public static func findSharedInscriptions(
        attestationsByEntry: [String: (label: String, attestations: [Attestation])]
    ) -> [SharedInscriptionMatch] {
        var byInscription: [String: (signum: String, words: [String: String])] = [:]
        for (entryId, info) in attestationsByEntry {
            for att in info.attestations {
                var row = byInscription[att.inscriptionId] ?? (signum: att.signum, words: [:])
                row.words[entryId] = info.label
                byInscription[att.inscriptionId] = row
            }
        }
        return byInscription.compactMap { inscriptionId, row in
            guard row.words.count >= 2 else { return nil }
            return SharedInscriptionMatch(
                inscriptionId: inscriptionId,
                signum: row.signum,
                matchedWords: row.words.values.sorted()
            )
        }
        .sorted { a, b in
            if a.matchedWords.count != b.matchedWords.count {
                return a.matchedWords.count > b.matchedWords.count
            }
            return a.signum < b.signum
        }
    }

    public struct StaveGroup: Identifiable, Equatable, Sendable {
        public var id: String { key }
        public let key: String
        public let label: String
        public let isVowel: Bool
        public let words: [String]
    }

    /// Groups draft items sharing an alliterative stave returned by the engine.
    public static func buildStaveGroups(
        items: [DraftItem],
        stavesByItemID: [String: StaveInfo]
    ) -> [StaveGroup] {
        var order: [String] = []
        var buckets: [String: StaveGroup] = [:]
        for item in items {
            guard let stave = stavesByItemID[item.id] else { continue }
            let isVowel = stave.kind == .vowel
            let key = isVowel ? "vowel" : "c:\(stave.value)"
            let label = isVowel ? "a vowel" : stave.value
            if var existing = buckets[key] {
                existing = StaveGroup(key: key, label: label, isVowel: isVowel, words: existing.words + [item.text])
                buckets[key] = existing
            } else {
                order.append(key)
                buckets[key] = StaveGroup(key: key, label: label, isVowel: isVowel, words: [item.text])
            }
        }
        return order.compactMap { key in
            guard let g = buckets[key], g.words.count >= 2 else { return nil }
            return g
        }
    }
}

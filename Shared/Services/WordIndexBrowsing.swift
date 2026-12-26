import Foundation

/// Grouping, letter-bucket ordering, and part-of-speech filtering for the
/// A-to-Z browse list over the bundled `WordIndex`.
public enum WordIndexBrowsing {
    public struct LetterSection: Identifiable, Sendable, Equatable {
        public var id: String { letter }
        public let letter: String
        public let displayTitle: String
        public let entries: [WordIndex.Entry]
    }

    public enum KindFilter: String, CaseIterable, Identifiable, Sendable {
        case all = "All kinds"
        case noun = "Nouns"
        case verb = "Verbs"
        case adj = "Adjectives"
        case pron = "Pronouns"
        case adv = "Adverbs"
        case prep = "Prepositions"
        case conj = "Conjunctions"
        case num = "Numerals"
        case propn = "Proper nouns"
        case other = "Other"

        public var id: String { rawValue }

        public func matches(pos: String) -> Bool {
            let normalized = pos.lowercased()
            switch self {
            case .all: return true
            case .noun: return normalized == "noun"
            case .verb: return normalized == "verb"
            case .adj: return normalized == "adj" || normalized == "adjective"
            case .pron: return normalized == "pron" || normalized == "pronoun"
            case .adv: return normalized == "adv" || normalized == "adverb"
            case .prep: return normalized == "adp" || normalized == "prep" || normalized == "preposition"
            case .conj: return normalized == "cconj" || normalized == "conj" || normalized == "conjunction"
            case .num: return normalized == "num" || normalized == "numeral"
            case .propn: return normalized == "propn"
            case .other:
                let primary: Set<String> = ["noun", "verb", "adj", "adjective", "pron", "pronoun", "adv", "adverb", "adp", "prep", "preposition", "cconj", "conj", "conjunction", "num", "numeral", "propn"]
                return !primary.contains(normalized)
            }
        }
    }

    public static let letterOrder: [String] =
        Array("abcdefghijklmnopqrst").map(String.init) + ["þ"] + Array("uvwxyz").map(String.init) + ["-"]

    private static let letterRank: [String: Int] = Dictionary(
        uniqueKeysWithValues: letterOrder.enumerated().map { ($1, $0) }
    )

    public static func indexLetter(for lemma: String) -> String {
        var cleaned = lemma.trimmingCharacters(in: .whitespacesAndNewlines)
        while cleaned.hasPrefix("*") { cleaned.removeFirst() }
        guard !cleaned.isEmpty, !cleaned.hasPrefix("-") else {
            return "-"
        }
        let first = String(cleaned.prefix(1)).lowercased()
        if first == "þ" { return "þ" }
        if first == "ƕ" { return "h" }
        if first == "æ" { return "a" }
        let decomposed = String(first.decomposedStringWithCanonicalMapping.unicodeScalars.filter {
            !$0.properties.generalCategory.isCombiningMark
        })
        let base = decomposed.isEmpty ? first : String(decomposed.prefix(1))
        if base == "æ" { return "a" }
        if base == "ǫ" { return "o" }
        return base.isEmpty ? "-" : base
    }

    public static func displayLetter(_ letter: String) -> String {
        switch letter {
        case "þ": return "Þ"
        case "-": return "-"
        default: return letter.uppercased()
        }
    }

    public static func sections(from entries: [WordIndex.Entry], filter: KindFilter) -> [LetterSection] {
        var buckets: [String: [WordIndex.Entry]] = [:]
        for entry in entries where filter.matches(pos: entry.pos) {
            let letter = indexLetter(for: entry.lemma)
            buckets[letter, default: []].append(entry)
        }
        return buckets.keys
            .sorted { (letterRank[$0] ?? 999) < (letterRank[$1] ?? 999) }
            .map { key in
                LetterSection(
                    letter: key,
                    displayTitle: displayLetter(key),
                    entries: buckets[key] ?? []
                )
            }
    }
}

private extension Unicode.GeneralCategory {
    var isCombiningMark: Bool {
        switch self {
        case .nonspacingMark, .spacingMark, .enclosingMark:
            return true
        default:
            return false
        }
    }
}

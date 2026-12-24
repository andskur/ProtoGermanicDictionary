import Foundation
import Wurda

/// Structures engine paradigm rows into display tables matching the web app and
/// `wurda forms` for nouns, adjectives, verbs, gendered pronouns/determiners,
/// and sparse/leftover slots.
public enum ParadigmGridBuilder {
    public struct SummaryItem: Identifiable, Sendable, Equatable {
        public let id: String
        public let label: String
        public let forms: [ParadigmForm]
    }

    public struct TableRow: Identifiable, Sendable, Equatable {
        public let id: String
        public let label: String
        public let cells: [[ParadigmForm]]
    }

    public struct TableBlock: Identifiable, Sendable, Equatable {
        public let id: String
        public let title: String?
        public let cornerHeader: String
        public let columns: [String]
        public let rows: [TableRow]
    }

    public struct LeftoverRow: Identifiable, Sendable, Equatable {
        public let id: String
        public let slot: String
        public let label: String
        public let forms: [ParadigmForm]
    }

    public enum Kind: String, Sendable, Equatable {
        case verb
        case adjective
        case gendered
        case nominal
        case other
    }

    public struct ViewData: Sendable, Equatable {
        public let kind: Kind
        public let summary: [SummaryItem]
        public let tables: [TableBlock]
        public let leftover: [LeftoverRow]

        public var isEmpty: Bool {
            summary.isEmpty && tables.isEmpty && leftover.isEmpty
        }

        public var allSlots: [(slot: String, label: String, forms: [ParadigmForm])] {
            var result: [(slot: String, label: String, forms: [ParadigmForm])] = []
            for item in summary {
                result.append((slot: item.label, label: item.label, forms: item.forms))
            }
            for table in tables {
                for row in table.rows {
                    for (idx, cell) in row.cells.enumerated() where !cell.isEmpty {
                        let col = idx < table.columns.count ? table.columns[idx] : ""
                        let prefix = table.title.map { "\($0), " } ?? ""
                        let label = "\(prefix)\(row.label), \(col)".lowercased()
                        result.append((slot: label, label: label, forms: cell))
                    }
                }
            }
            for row in leftover where !row.forms.isEmpty {
                result.append((slot: row.slot, label: row.label, forms: row.forms))
            }
            return result
        }
    }

    private static let humanSlotTable: [(String, String, String)] = [
        ("Strength", "Strong", "strong"), ("Strength", "Weak", "weak"),
        ("Degree", "Pos", "positive"), ("Degree", "Cmp", "comparative"), ("Degree", "Sup", "superlative"),
        ("Gender", "Masc", "masculine"), ("Gender", "Fem", "feminine"), ("Gender", "Neut", "neuter"),
        ("Case", "Nom", "nominative"), ("Case", "Voc", "vocative"), ("Case", "Acc", "accusative"),
        ("Case", "Gen", "genitive"), ("Case", "Dat", "dative"), ("Case", "Ins", "instrumental"),
        ("Person", "1", "1st person"), ("Person", "2", "2nd person"), ("Person", "3", "3rd person"),
        ("Number", "Sing", "singular"), ("Number", "Dual", "dual"), ("Number", "Plur", "plural"),
        ("Tense", "Pres", "present"), ("Tense", "Past", "past"),
        ("Mood", "Ind", "indicative"), ("Mood", "Sub", "subjunctive"), ("Mood", "Imp", "imperative"),
        ("Voice", "Act", "active"), ("Voice", "Pass", "passive"),
        ("VerbForm", "Inf", "infinitive"), ("VerbForm", "Part", "participle"),
    ]

    private static let verbRows: [(String, String, String)] = [
        ("1st sg", "1", "Sing"), ("2nd sg", "2", "Sing"), ("3rd sg", "3", "Sing"),
        ("1st du", "1", "Dual"), ("2nd du", "2", "Dual"),
        ("1st pl", "1", "Plur"), ("2nd pl", "2", "Plur"), ("3rd pl", "3", "Plur"),
    ]

    private struct VerbBlockSpec {
        let id: String
        let title: String
        let tense: String
        let voice: String
        let moods: [String]
        let columns: [String]
    }

    private static let verbBlocks: [VerbBlockSpec] = [
        VerbBlockSpec(id: "present-active", title: "Present active", tense: "Pres", voice: "Act", moods: ["Ind", "Sub", "Imp"], columns: ["Indicative", "Subjunctive", "Imperative"]),
        VerbBlockSpec(id: "past-active", title: "Past active", tense: "Past", voice: "Act", moods: ["Ind", "Sub"], columns: ["Indicative", "Subjunctive"]),
        VerbBlockSpec(id: "present-passive", title: "Present passive", tense: "Pres", voice: "Pass", moods: ["Ind", "Sub"], columns: ["Indicative", "Subjunctive"]),
    ]

    private static let genderCols: [(String, String)] = [("Masc", "Masculine"), ("Fem", "Feminine"), ("Neut", "Neuter")]
    private static let genderedCases: [(String, String)] = [
        ("Nom", "Nominative"), ("Acc", "Accusative"), ("Gen", "Genitive"), ("Dat", "Dative"), ("Ins", "Instrumental"),
    ]
    private static let genderedRows: [(String, String, String)] = [("Sing", "sg"), ("Dual", "du"), ("Plur", "pl")].flatMap { nv, abbr in
        genderedCases.map { cv, label in ("\(label) \(abbr)", cv, nv) }
    }

    private static let nominalCases: [(String, String)] = [
        ("Nom", "Nominative"), ("Voc", "Vocative"), ("Acc", "Accusative"),
        ("Gen", "Genitive"), ("Dat", "Dative"), ("Ins", "Instrumental"),
    ]
    private static let nominalNums: [(String, String)] = [("Sing", "Singular"), ("Dual", "Dual"), ("Plur", "Plural")]

    public static func build(rows: [ParadigmRow]) -> ViewData {
        guard !rows.isEmpty else {
            return ViewData(kind: .other, summary: [], tables: [], leftover: [])
        }
        let parsed = rows.map { parseUDPairs($0.slot).map { Dictionary(uniqueKeysWithValues: $0) } }
        if parsed.contains(where: { $0?["VerbForm"] != nil }) {
            return buildVerbView(rows: rows, parsed: parsed)
        }
        if parsed.contains(where: { $0?["Strength"] != nil || $0?["Degree"] != nil }) {
            return buildAdjectiveView(rows: rows, parsed: parsed)
        }
        if parsed.contains(where: { dict in
            guard let dict else { return false }
            return dict.count == 3 && dict["Case"] != nil && dict["Gender"] != nil && dict["Number"] != nil
        }) {
            return buildGenderedView(rows: rows, parsed: parsed)
        }
        if parsed.contains(where: { dict in
            guard let dict else { return false }
            return dict.count == 2 && dict["Case"] != nil && dict["Number"] != nil
        }) {
            return buildNominalView(rows: rows, parsed: parsed)
        }
        return ViewData(
            kind: .other,
            summary: [],
            tables: [],
            leftover: rows.map { LeftoverRow(id: $0.slot, slot: $0.slot, label: humanSlot($0.slot), forms: $0.forms) }
        )
    }

    public static func humanSlot(_ slot: String) -> String {
        guard let pairs = parseUDPairs(slot) else {
            let parts = slot
                .split(whereSeparator: { "|._ ".contains($0) })
                .map { raw -> String in
                    let s = String(raw)
                    let value = s.firstIndex(of: "=").map { String(s[s.index(after: $0)...]) } ?? s
                    return value.trimmingCharacters(in: .whitespaces).lowercased()
                        .replacingOccurrences(of: "_", with: " ")
                        .replacingOccurrences(of: "-", with: " ")
                }
                .filter { !$0.isEmpty }
            return parts.isEmpty ? "other form" : parts.joined(separator: " ")
        }
        let map = Dictionary(uniqueKeysWithValues: pairs)
        var words: [String] = []
        var used = Set<String>()
        for (tk, tv, label) in humanSlotTable {
            if map[tk] == tv {
                words.append(label)
                used.insert(tk)
            }
        }
        for (k, v) in pairs {
            if used.contains(k) || (k == "VerbForm" && v == "Fin") { continue }
            let cleaned = v.lowercased()
                .replacingOccurrences(of: "_", with: " ")
                .replacingOccurrences(of: "-", with: " ")
                .trimmingCharacters(in: .whitespaces)
            if !cleaned.isEmpty { words.append(cleaned) }
        }
        return words.isEmpty ? "other form" : words.joined(separator: " ")
    }

    private static func parseUDPairs(_ slot: String) -> [(String, String)]? {
        guard !slot.isEmpty else { return nil }
        var pairs: [(String, String)] = []
        var seen = Set<String>()
        for part in slot.split(separator: "|", omittingEmptySubsequences: false) {
            guard let eq = part.firstIndex(of: "="), eq > part.startIndex else { return nil }
            let key = String(part[..<eq]).trimmingCharacters(in: .whitespaces)
            let val = String(part[part.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            guard !key.isEmpty, !val.isEmpty, !seen.contains(key) else { return nil }
            seen.insert(key)
            pairs.append((key, val))
        }
        return pairs.isEmpty ? nil : pairs
    }

    private static func emptyGrid(_ rows: Int, _ cols: Int) -> [[[ParadigmForm]]] {
        Array(repeating: Array(repeating: [], count: cols), count: rows)
    }

    private static func finalizeTable(
        id: String,
        title: String?,
        cornerHeader: String,
        columns: [String],
        rowLabels: [String],
        grid: [[[ParadigmForm]]]
    ) -> TableBlock? {
        var outRows: [TableRow] = []
        for (i, label) in rowLabels.enumerated() {
            if grid[i].contains(where: { !$0.isEmpty }) {
                outRows.append(TableRow(id: "\(id)-\(i)", label: label, cells: grid[i]))
            }
        }
        return outRows.isEmpty ? nil : TableBlock(id: id, title: title, cornerHeader: cornerHeader, columns: columns, rows: outRows)
    }

    private static func collectLeftover(rows: [ParadigmRow], used: [Bool]) -> [LeftoverRow] {
        var out: [LeftoverRow] = []
        for i in rows.indices where !used[i] {
            out.append(LeftoverRow(id: rows[i].slot, slot: rows[i].slot, label: humanSlot(rows[i].slot), forms: rows[i].forms))
        }
        return out
    }

    private static func buildSummary(_ items: [(String, [ParadigmForm])]) -> [SummaryItem] {
        items.compactMap { label, forms in
            forms.isEmpty ? nil : SummaryItem(id: label, label: label, forms: forms)
        }
    }

    private static func buildVerbView(rows: [ParadigmRow], parsed: [[String: String]?]) -> ViewData {
        var used = Array(repeating: false, count: rows.count)
        var inf: [ParadigmForm] = []
        var presPart: [ParadigmForm] = []
        var pastPart: [ParadigmForm] = []
        var grids = verbBlocks.map { emptyGrid(verbRows.count, $0.moods.count) }

        for i in rows.indices {
            guard let m = parsed[i], !rows[i].forms.isEmpty else { continue }
            let vf = m["VerbForm"]
            if m.count == 1 && vf == "Inf" {
                inf.append(contentsOf: rows[i].forms)
                used[i] = true
                continue
            }
            if m.count == 2 && vf == "Part" {
                if m["Tense"] == "Pres" {
                    presPart.append(contentsOf: rows[i].forms)
                    used[i] = true
                    continue
                }
                if m["Tense"] == "Past" {
                    pastPart.append(contentsOf: rows[i].forms)
                    used[i] = true
                    continue
                }
            }
            guard m.count == 6 && vf == "Fin" else { continue }
            guard let rIdx = verbRows.firstIndex(where: { $0.1 == m["Person"] && $0.2 == m["Number"] }),
                  let bIdx = verbBlocks.firstIndex(where: { $0.tense == m["Tense"] && $0.voice == m["Voice"] }),
                  let cIdx = verbBlocks[bIdx].moods.firstIndex(of: m["Mood"] ?? "") else {
                continue
            }
            grids[bIdx][rIdx][cIdx].append(contentsOf: rows[i].forms)
            used[i] = true
        }

        let rowLabels = verbRows.map(\.0)
        let tables = verbBlocks.enumerated().compactMap { idx, spec in
            finalizeTable(id: spec.id, title: spec.title, cornerHeader: "", columns: spec.columns, rowLabels: rowLabels, grid: grids[idx])
        }
        return ViewData(
            kind: .verb,
            summary: buildSummary([("Infinitive", inf), ("Present participle", presPart), ("Past participle", pastPart)]),
            tables: tables,
            leftover: collectLeftover(rows: rows, used: used)
        )
    }

    private static func buildAdjectiveView(rows: [ParadigmRow], parsed: [[String: String]?]) -> ViewData {
        var used = Array(repeating: false, count: rows.count)
        var cmp: [ParadigmForm] = []
        var sup: [ParadigmForm] = []
        var strong = emptyGrid(genderedRows.count, genderCols.count)
        var weak = emptyGrid(genderedRows.count, genderCols.count)

        for i in rows.indices {
            guard let m = parsed[i], !rows[i].forms.isEmpty else { continue }
            if m.count == 1 {
                if m["Degree"] == "Cmp" { cmp.append(contentsOf: rows[i].forms); used[i] = true; continue }
                if m["Degree"] == "Sup" { sup.append(contentsOf: rows[i].forms); used[i] = true; continue }
            }
            guard m.count == 4,
                  let rIdx = genderedRows.firstIndex(where: { $0.1 == m["Case"] && $0.2 == m["Number"] }),
                  let cIdx = genderCols.firstIndex(where: { $0.0 == m["Gender"] }) else {
                continue
            }
            if m["Strength"] == "Strong" {
                strong[rIdx][cIdx].append(contentsOf: rows[i].forms)
                used[i] = true
            } else if m["Strength"] == "Weak" {
                weak[rIdx][cIdx].append(contentsOf: rows[i].forms)
                used[i] = true
            }
        }

        let genderLabels = genderCols.map(\.1)
        let rowLabels = genderedRows.map(\.0)
        var tables: [TableBlock] = []
        if let t = finalizeTable(id: "strong", title: "Strong", cornerHeader: "", columns: genderLabels, rowLabels: rowLabels, grid: strong) {
            tables.append(t)
        }
        if let t = finalizeTable(id: "weak", title: "Weak", cornerHeader: "", columns: genderLabels, rowLabels: rowLabels, grid: weak) {
            tables.append(t)
        }
        return ViewData(
            kind: .adjective,
            summary: buildSummary([("Comparative", cmp), ("Superlative", sup)]),
            tables: tables,
            leftover: collectLeftover(rows: rows, used: used)
        )
    }

    private static func buildGenderedView(rows: [ParadigmRow], parsed: [[String: String]?]) -> ViewData {
        var used = Array(repeating: false, count: rows.count)
        var grid = emptyGrid(genderedRows.count, genderCols.count)
        for i in rows.indices {
            guard let m = parsed[i], m.count == 3, !rows[i].forms.isEmpty,
                  let rIdx = genderedRows.firstIndex(where: { $0.1 == m["Case"] && $0.2 == m["Number"] }),
                  let cIdx = genderCols.firstIndex(where: { $0.0 == m["Gender"] }) else {
                continue
            }
            grid[rIdx][cIdx].append(contentsOf: rows[i].forms)
            used[i] = true
        }
        let table = finalizeTable(
            id: "gendered",
            title: nil,
            cornerHeader: "",
            columns: genderCols.map(\.1),
            rowLabels: genderedRows.map(\.0),
            grid: grid
        )
        return ViewData(
            kind: .gendered,
            summary: [],
            tables: table.map { [$0] } ?? [],
            leftover: collectLeftover(rows: rows, used: used)
        )
    }

    private static func buildNominalView(rows: [ParadigmRow], parsed: [[String: String]?]) -> ViewData {
        var used = Array(repeating: false, count: rows.count)
        var raw = emptyGrid(nominalCases.count, nominalNums.count)
        var active = Array(repeating: false, count: nominalNums.count)

        for i in rows.indices {
            guard let m = parsed[i], m.count == 2, !rows[i].forms.isEmpty,
                  let rIdx = nominalCases.firstIndex(where: { $0.0 == m["Case"] }),
                  let cIdx = nominalNums.firstIndex(where: { $0.0 == m["Number"] }) else {
                continue
            }
            raw[rIdx][cIdx].append(contentsOf: rows[i].forms)
            active[cIdx] = true
            used[i] = true
        }

        let activeIdxs = nominalNums.indices.filter { active[$0] }
        let table = finalizeTable(
            id: "nominal",
            title: nil,
            cornerHeader: "Case",
            columns: activeIdxs.map { nominalNums[$0].1 },
            rowLabels: nominalCases.map(\.1),
            grid: raw.map { row in activeIdxs.map { row[$0] } }
        )
        return ViewData(
            kind: .nominal,
            summary: [],
            tables: table.map { [$0] } ?? [],
            leftover: collectLeftover(rows: rows, used: used)
        )
    }
}

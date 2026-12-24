import CryptoKit
import Foundation
import Wurda

// Generates word-index.json matching the web app format, with an extra
// packSha256 field so the iOS app verifies the index matches its lexicon pack.

private let initialPrefixes: [String] = Array("abcdefghijklmnopqrstuvwxyz").map(String.init) + ["þ", "-"]
private let childChars: [String] = Array("abcdefghijklmnopqrstuvwxyz ").map(String.init)
private let letterOrder: [String] = Array("abcdefghijklmnopqrst").map(String.init) + ["þ"] + Array("uvwxyz").map(String.init) + ["-"]
private let letterRank: [String: Int] = Dictionary(uniqueKeysWithValues: letterOrder.enumerated().map { ($1, $0) })

struct CollectedEntry {
    let id: String
    let lemma: String
    let pos: String
    let wordClass: String?
    let gloss: String
    let attested: Bool
}

enum RawJSON: Encodable {
    case string(String)
    case bool(Bool)
    case null

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .bool(let b): try c.encode(b)
        case .null: try c.encodeNil()
        }
    }
}

struct IndexPayload: Encodable {
    let format: Int = 1
    let lexiconRelease: String?
    let inscriptionsRelease: String?
    let packSha256: String
    let count: Int
    let fields: [String] = ["id", "lemma", "pos", "class", "gloss", "attested"]
    let entries: [[RawJSON]]
}

private func stripLeadingAsterisks(_ s: String) -> String {
    var result = s.trimmingCharacters(in: .whitespacesAndNewlines)
    while result.hasPrefix("*") {
        result.removeFirst()
    }
    return result
}

private func stripLeadingHyphens(_ s: String) -> String {
    var result = s
    while result.hasPrefix("-") {
        result.removeFirst()
    }
    return result
}

private func stripCombiningMarks(_ s: String) -> String {
    String(s.unicodeScalars.filter { !$0.properties.generalCategory.isCombining })
}

private extension Unicode.GeneralCategory {
    var isCombining: Bool {
        switch self {
        case .nonspacingMark, .spacingMark, .enclosingMark:
            return true
        default:
            return false
        }
    }
}

private func indexLetter(for lemma: String) -> String {
    let cleaned = stripLeadingAsterisks(lemma)
    guard !cleaned.isEmpty, !cleaned.hasPrefix("-") else {
        return "-"
    }
    let first = String(cleaned.prefix(1)).lowercased()
    if first == "þ" { return "þ" }
    if first == "ƕ" { return "h" }
    if first == "æ" { return "a" }
    let decomposed = stripCombiningMarks(first.decomposedStringWithCanonicalMapping)
    let base = decomposed.isEmpty ? first : String(decomposed.prefix(1))
    if base == "æ" { return "a" }
    if base == "ǫ" { return "o" }
    return base.isEmpty ? "-" : base
}

private func sortKey(for lemma: String) -> String {
    let cleaned = stripLeadingHyphens(stripLeadingAsterisks(lemma))
    var out = ""
    for scalar in cleaned.decomposedStringWithCanonicalMapping.unicodeScalars {
        if scalar.properties.generalCategory.isCombining { continue }
        let lower = String(scalar).lowercased()
        switch lower {
        case "þ": out += "t\u{FFFF}"
        case "ƕ": out += "hw"
        case "æ": out += "ae"
        case "ǫ": out += "o"
        default: out += lower
        }
    }
    return out
}

private func parseArgs() -> (lexicon: URL, inscriptions: URL, out: URL) {
    var lexicon: String?
    var inscriptions: String?
    var out: String?
    var i = 1
    let args = CommandLine.arguments
    while i < args.count {
        switch args[i] {
        case "--lexicon":
            i += 1
            lexicon = args[i]
        case "--inscriptions":
            i += 1
            inscriptions = args[i]
        case "--out":
            i += 1
            out = args[i]
        default:
            fputs("Unknown argument: \(args[i])\n", stderr)
            exit(2)
        }
        i += 1
    }
    guard let lexicon, let inscriptions, let out else {
        fputs("Usage: WordIndexGenerator --lexicon <wpk> --inscriptions <wpk> --out <json>\n", stderr)
        exit(2)
    }
    return (URL(fileURLWithPath: lexicon), URL(fileURLWithPath: inscriptions), URL(fileURLWithPath: out))
}

private func sha256Hex(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

let (lexiconURL, inscriptionsURL, outURL) = parseArgs()
let lexiconData = try Data(contentsOf: lexiconURL)
let packSHA = sha256Hex(lexiconData)

let engine = try Wurda(lexicon: lexiconURL, inscriptions: inscriptionsURL, verify: .signed)
let info = try engine.info()
let expectedCount = info.packs.reduce(0) { $0 + Int($1.counts.entries) }
let lexiconRelease = info.packs.first?.dataVersion
let inscriptionsRelease = info.inscriptionsPack?.dataVersion

let limit: Int = 100
let maxDepth = 24
var visited = Set<String>()
var queue = initialPrefixes
var entriesById: [String: CollectedEntry] = [:]
var queries = 0

while !queue.isEmpty {
    let prefix = queue.removeFirst()
    if visited.contains(prefix) { continue }
    visited.insert(prefix)

    let res = try engine.search(SearchRequest(
        query: prefix,
        language: nil,
        mode: .headword,
        limit: limit,
        typos: false,
        attestedOnly: false
    ))
    queries += 1

    for hit in res.hits {
        if entriesById[hit.entryId] == nil {
            entriesById[hit.entryId] = CollectedEntry(
                id: hit.entryId,
                lemma: hit.lemma,
                pos: hit.pos,
                wordClass: hit.class,
                gloss: hit.glossPreview,
                attested: hit.label.kind == .attested
            )
        }
    }

    if (res.truncated || res.hits.count >= limit) && prefix.count < maxDepth {
        for ch in childChars {
            let next = prefix + ch
            if !visited.contains(next) {
                queue.append(next)
            }
        }
    }
}

guard entriesById.count == expectedCount else {
    fputs("error: collected \(entriesById.count) unique entries, expected \(expectedCount) after \(queries) queries\n", stderr)
    exit(1)
}

let sorted = entriesById.values.sorted { a, b in
    let la = indexLetter(for: a.lemma)
    let lb = indexLetter(for: b.lemma)
    let ra = letterRank[la] ?? (letterOrder.count - 1)
    let rb = letterRank[lb] ?? (letterOrder.count - 1)
    if ra != rb { return ra < rb }
    if la != lb { return la < lb }
    let ka = sortKey(for: a.lemma)
    let kb = sortKey(for: b.lemma)
    if ka != kb { return ka < kb }
    if a.lemma != b.lemma { return a.lemma < b.lemma }
    return a.id < b.id
}

let payload = IndexPayload(
    lexiconRelease: lexiconRelease,
    inscriptionsRelease: inscriptionsRelease,
    packSha256: packSHA,
    count: sorted.count,
    entries: sorted.map { entry in
        [
            .string(entry.id),
            .string(entry.lemma),
            .string(entry.pos),
            entry.wordClass.map(RawJSON.string) ?? .null,
            .string(entry.gloss),
            .bool(entry.attested),
        ]
    }
)

let encoder = JSONEncoder()
encoder.outputFormatting = [.withoutEscapingSlashes]
let json = try encoder.encode(payload)
let tmpURL = outURL.appendingPathExtension("tmp.\(ProcessInfo.processInfo.processIdentifier)")
try json.write(to: tmpURL, options: .atomic)
if FileManager.default.fileExists(atPath: outURL.path) {
    try FileManager.default.removeItem(at: outURL)
}
try FileManager.default.moveItem(at: tmpURL, to: outURL)

print("Wrote \(outURL.path): \(sorted.count) entries (\(queries) queries, \(json.count) bytes, packSha256=\(packSHA))")

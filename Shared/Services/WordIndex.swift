import CryptoKit
import Foundation

/// Compact A-to-Z word index bundled at build time from the signed lexicon pack.
///
/// The format matches the web app's `word-index.json` with an additional
/// `packSha256` field so the app can verify the index belongs to the exact
/// lexicon pack loaded at runtime.
public struct WordIndex: Sendable {
    public struct Entry: Identifiable, Equatable, Sendable {
        public let id: String
        public let lemma: String
        public let pos: String
        public let wordClass: String?
        public let gloss: String
        public let attested: Bool
    }

    public let lexiconRelease: String?
    public let inscriptionsRelease: String?
    public let packSha256: String
    public let count: Int
    public let entries: [Entry]

    public enum LoadError: Error, Equatable, Sendable {
        case missingFile
        case invalidJSON
        case unsupportedFormat(Int)
        case invalidFields
        case countMismatch(expected: Int, actual: Int)
        case packDigestMismatch(expected: String, actual: String)
    }

    private struct RawPayload: Decodable {
        let format: Int
        let lexiconRelease: String?
        let inscriptionsRelease: String?
        let packSha256: String
        let count: Int
        let fields: [String]
        let entries: [[RawValue]]
    }

    private enum RawValue: Decodable {
        case string(String)
        case bool(Bool)
        case null

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if container.decodeNil() {
                self = .null
            } else if let b = try? container.decode(Bool.self) {
                self = .bool(b)
            } else if let s = try? container.decode(String.self) {
                self = .string(s)
            } else {
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "Expected string, bool, or null in word index entry"
                )
            }
        }

        var stringValue: String? {
            if case .string(let value) = self { return value }
            return nil
        }

        var boolValue: Bool? {
            if case .bool(let value) = self { return value }
            return nil
        }
    }

    /// Parses `word-index.json` bytes and verifies that the index belongs to
    /// the lexicon pack with digest `expectedPackSHA256`.
    public static func decode(
        data: Data,
        expectedPackSHA256: String
    ) throws -> WordIndex {
        let raw: RawPayload
        do {
            raw = try JSONDecoder().decode(RawPayload.self, from: data)
        } catch {
            throw LoadError.invalidJSON
        }

        guard raw.format == 1 else {
            throw LoadError.unsupportedFormat(raw.format)
        }

        let expectedFields = ["id", "lemma", "pos", "class", "gloss", "attested"]
        guard raw.fields == expectedFields else {
            throw LoadError.invalidFields
        }

        let normalizedExpected = expectedPackSHA256.lowercased()
        let normalizedActual = raw.packSha256.lowercased()
        guard normalizedActual == normalizedExpected else {
            throw LoadError.packDigestMismatch(
                expected: normalizedExpected,
                actual: normalizedActual
            )
        }

        var parsed: [Entry] = []
        parsed.reserveCapacity(raw.entries.count)
        for row in raw.entries {
            guard row.count == 6,
                  let id = row[0].stringValue,
                  let lemma = row[1].stringValue,
                  let pos = row[2].stringValue,
                  let gloss = row[4].stringValue,
                  let attested = row[5].boolValue else {
                throw LoadError.invalidJSON
            }
            parsed.append(Entry(
                id: id,
                lemma: lemma,
                pos: pos,
                wordClass: row[3].stringValue,
                gloss: gloss,
                attested: attested
            ))
        }

        guard parsed.count == raw.count else {
            throw LoadError.countMismatch(expected: raw.count, actual: parsed.count)
        }

        return WordIndex(
            lexiconRelease: raw.lexiconRelease,
            inscriptionsRelease: raw.inscriptionsRelease,
            packSha256: normalizedActual,
            count: raw.count,
            entries: parsed
        )
    }

    /// Computes lowercase hex SHA-256 digest for pack bytes.
    public static func sha256Hex(of data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// Computes lowercase hex SHA-256 digest by streaming a file in chunks,
    /// avoiding loading the entire pack into memory at once.
    public static func sha256Hex(ofFileAt url: URL, chunkSize: Int = 64 * 1024) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: chunkSize) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

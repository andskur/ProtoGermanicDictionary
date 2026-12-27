import WurdaDictionaryCore
import XCTest
#if os(macOS)
@testable import ProtoGermanicDictionaryMac
#elseif os(watchOS)
@testable import ProtoGermanicDictionaryWatch
#else
@testable import ProtoGermanicDictionary
#endif

final class WordIndexTests: XCTestCase {
    private func makePayload(
        format: Int = 1,
        packSha256: String = "abcd",
        count: Int = 2,
        fields: [String] = ["id", "lemma", "pos", "class", "gloss", "attested"]
    ) -> Data {
        let json: [String: Any] = [
            "format": format,
            "lexiconRelease": "2026.10.01-3",
            "inscriptionsRelease": "2026.12.20-1",
            "packSha256": packSha256,
            "count": count,
            "fields": fields,
            "entries": [
                ["gem-pro/hurna-1", "hurną", "noun", "a-stem", "horn", true],
                ["gem-pro/swerda-1", "swerdą", "noun", NSNull(), "sword", false],
            ],
        ]
        return try! JSONSerialization.data(withJSONObject: json)
    }

    func testDecodesValidWordIndexMatchingPackDigest() throws {
        let data = makePayload(packSha256: "ABCD")
        let index = try WordIndex.decode(data: data, expectedPackSHA256: "abcd")
        XCTAssertEqual(index.count, 2)
        XCTAssertEqual(index.lexiconRelease, "2026.10.01-3")
        XCTAssertEqual(index.inscriptionsRelease, "2026.12.20-1")
        XCTAssertEqual(index.entries[0].id, "gem-pro/hurna-1")
        XCTAssertEqual(index.entries[0].wordClass, "a-stem")
        XCTAssertTrue(index.entries[0].attested)
        XCTAssertNil(index.entries[1].wordClass)
        XCTAssertFalse(index.entries[1].attested)
    }

    func testRejectsPackDigestMismatch() {
        let data = makePayload(packSha256: "1111")
        XCTAssertThrowsError(try WordIndex.decode(data: data, expectedPackSHA256: "2222")) { error in
            XCTAssertEqual(
                error as? WordIndex.LoadError,
                .packDigestMismatch(expected: "2222", actual: "1111")
            )
        }
    }

    func testRejectsCountMismatch() {
        let data = makePayload(count: 3)
        XCTAssertThrowsError(try WordIndex.decode(data: data, expectedPackSHA256: "abcd")) { error in
            XCTAssertEqual(
                error as? WordIndex.LoadError,
                .countMismatch(expected: 3, actual: 2)
            )
        }
    }

    func testRejectsUnsupportedFormat() {
        let data = makePayload(format: 2)
        XCTAssertThrowsError(try WordIndex.decode(data: data, expectedPackSHA256: "abcd")) { error in
            XCTAssertEqual(error as? WordIndex.LoadError, .unsupportedFormat(2))
        }
    }

    func testBundledWordIndexKindFilterCounts() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let index = await service.startupBundle().wordIndex

        func count(for filter: WordIndexBrowsing.KindFilter) -> Int {
            WordIndexBrowsing.sections(from: index.entries, filter: filter, alphabet: ProtoGermanicConfig.current.alphabetConfig)
                .reduce(0) { $0 + $1.entries.count }
        }

        XCTAssertEqual(index.count, 5_764)
        XCTAssertEqual(count(for: .all), 5_764)
        XCTAssertEqual(count(for: .prep), 28)
        XCTAssertEqual(count(for: .conj), 15)
        XCTAssertEqual(count(for: .other), 144)

        let specificFilters = WordIndexBrowsing.KindFilter.allCases.filter { $0 != .all }
        var total = 0
        for filter in specificFilters {
            let filterCount = count(for: filter)
            XCTAssertGreaterThan(filterCount, 0, "Expected at least one word for \(filter.rawValue)")
            total += filterCount
        }
        XCTAssertEqual(total, 5_764)
        XCTAssertEqual(total, index.count)

        for entry in index.entries {
            let matching = specificFilters.filter { $0.matches(pos: entry.pos) }
            XCTAssertEqual(matching.count, 1, "Expected \(entry.id) (pos: \(entry.pos)) to match exactly one filter")
        }
    }

    func testHumanPOSMapsUniversalDependenciesTags() async throws {
        for raw in ["adp", "cconj", "x"] {
            XCTAssertNotEqual(AppFormatting.humanPOS(raw), raw)
            XCTAssertNotEqual(AppFormatting.humanPOS(raw.uppercased()), raw)
            XCTAssertNotEqual(AppFormatting.humanPOS(raw.uppercased()), raw.uppercased())
        }

        XCTAssertEqual(AppFormatting.humanPOS("adp"), "preposition")
        XCTAssertEqual(AppFormatting.humanPOS("prep"), "preposition")
        XCTAssertEqual(AppFormatting.humanPOS("preposition"), "preposition")
        XCTAssertEqual(AppFormatting.humanPOS("cconj"), "conjunction")
        XCTAssertEqual(AppFormatting.humanPOS("conj"), "conjunction")
        XCTAssertEqual(AppFormatting.humanPOS("conjunction"), "conjunction")
        XCTAssertEqual(AppFormatting.humanPOS("x"), "affix")
        XCTAssertEqual(AppFormatting.humanPOS("affix"), "affix")
        XCTAssertEqual(AppFormatting.humanPOS("prefix"), "prefix")
        XCTAssertEqual(AppFormatting.humanPOS("suffix"), "suffix")
        XCTAssertEqual(AppFormatting.humanClassLine(pos: "adp", gender: nil, wordClass: nil), "preposition")

        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let index = await service.startupBundle().wordIndex
        let uniquePOS = Set(index.entries.map { $0.pos.lowercased() })
        for pos in uniquePOS {
            let label = AppFormatting.humanPOS(pos)
            XCTAssertFalse(["adp", "cconj", "x"].contains(label), "Raw UD tag \(pos) leaked from humanPOS")
        }
    }
}

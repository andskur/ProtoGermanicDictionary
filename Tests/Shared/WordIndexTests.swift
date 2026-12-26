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
}

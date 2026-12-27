import Wurda
import WurdaDictionaryCore
import XCTest
@testable import ProtoGermanicDictionary

final class PartGTests: XCTestCase {
    func testDraftEkHrabnazHurnaTawidoHas20RunesAndMatchesDR12() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let write = try await service.write(WriteRequest(
            textOrId: "ek hrabnaz hurną tawidǭ",
            pairing: "gem-pro.elder-futhark",
            separator: .singleDot,
            trace: false
        ))
        let count = DraftHelpers.countRunesWithoutSeparators(write.text)
        XCTAssertEqual(count, 20)

        var attMap: [String: (label: String, attestations: [Attestation])] = [:]
        for (id, label) in [
            ("gem-pro/ek-1", "ek"),
            ("gem-pro/hrabnaz-1", "hrabnaz"),
            ("gem-pro/hurna-1", "hurną"),
            ("gem-pro/tawjana-1", "tawidǭ"),
        ] {
            let res = try await service.attestations(id)
            attMap[id] = (label: label, attestations: res.attestations)
        }
        let shared = DraftHelpers.findSharedInscriptions(attestationsByEntry: attMap)
        let dr12 = try XCTUnwrap(shared.first { $0.signum == "DR 12" })
        XCTAssertEqual(Set(dr12.matchedWords), Set(["ek", "hurną", "tawidǭ"]))
    }

    func testExportImportMatchesWebFormatAndNeverDeletesOrCorrupts() throws {
        let existingWord = SavedWordRecord(entryId: "gem-pro/hurna-1", savedAt: "2026-12-24T00:00:00.000Z")
        let existingDraft = DraftRecord(
            id: "draft-1",
            name: "Horn",
            separator: .singleDot,
            items: [
                .entry(id: "i1", entryId: "gem-pro/hurna-1", form: "hurną", slot: "accusative singular", lineBreakAfter: false),
                .free(id: "i2", text: "ek", lineBreakAfter: true),
            ],
            createdAt: "2026-12-24T00:00:00.000Z",
            updatedAt: "2026-12-24T00:00:00.000Z"
        )
        let exported = try SavedDataStore.serializeExport(savedWords: [existingWord], drafts: [existingDraft])
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: exported) as? [String: Any])
        XCTAssertEqual(obj["format"] as? String, "wurda-web-export")
        XCTAssertEqual(obj["version"] as? Int, 1)

        let incoming = try SavedDataStore.serializeExport(
            savedWords: [
                existingWord,
                SavedWordRecord(entryId: "gem-pro/hrabnaz-1", savedAt: "2026-12-24T00:01:00.000Z"),
            ],
            drafts: [existingDraft]
        )
        let merged = SavedDataStore.parseAndMergeImport(
            rawData: incoming,
            currentWords: [existingWord],
            currentDrafts: [existingDraft]
        )
        guard case .success(let words, let drafts, let summary) = merged else {
            return XCTFail("Expected successful merge")
        }
        XCTAssertEqual(words.count, 2)
        XCTAssertEqual(drafts.count, 1)
        XCTAssertEqual(summary.addedWords, 1)
        XCTAssertEqual(summary.skippedWords, 1)
        XCTAssertEqual(summary.addedDrafts, 0)
        XCTAssertEqual(summary.skippedDrafts, 1)

        let broken = SavedDataStore.parseAndMergeImport(
            rawData: Data("{broken".utf8),
            currentWords: [existingWord],
            currentDrafts: [existingDraft]
        )
        if case .success = broken {
            XCTFail("Broken JSON must fail without changing state")
        }

        let wrongFormat = Data("{\"format\":\"other\",\"version\":1,\"exportedAt\":\"x\",\"savedWords\":[],\"drafts\":[]}".utf8)
        let rejected = SavedDataStore.parseAndMergeImport(
            rawData: wrongFormat,
            currentWords: [existingWord],
            currentDrafts: [existingDraft]
        )
        if case .success = rejected {
            XCTFail("Wrong format must fail without changing state")
        }
    }

    func testCompareReturnsAlliterationGroupForHurnaAndHrabnaz() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let res = try await service.compare(CompareRequest(
            words: ["gem-pro/hurna-1", "gem-pro/hrabnaz-1", "gem-pro/wulfaz-1"],
            language: "gem-pro"
        ))
        guard case .compared(let payload) = res else {
            return XCTFail("Expected compared payload")
        }
        XCTAssertEqual(payload.words.count, 3)
        XCTAssertTrue(payload.alliterationGroups.contains { group in
            group.stave == "h" && Set(group.entryIds) == Set(["gem-pro/hurna-1", "gem-pro/hrabnaz-1"])
        })
    }
}

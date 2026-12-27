import Wurda
import WurdaDictionaryCore
import XCTest
@testable import ProtoGermanicDictionary

final class PartFTests: XCTestCase {
    func testWriteHurnaReturnsElderFutharkReconstructedWithTrace() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let res = try await service.write(WriteRequest(
            textOrId: "hurną",
            pairing: "gem-pro.elder-futhark",
            separator: .space,
            trace: true
        ))
        XCTAssertEqual(res.text, "ᚺᚢᚱᚾᚨ")
        XCTAssertEqual(res.label.kind, .reconstructed)
        XCTAssertFalse(res.trace.isEmpty)
    }

    func testReadWithPairingReturnsWordCandidates() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let hildiz = try await service.read(ReadRequest(
            runes: "ᚺᛁᛚᛞᛁᛉ",
            pairing: "gem-pro.elder-futhark",
            maxCandidates: 10
        ))
        XCTAssertEqual(hildiz.transliteration, "hildiz")
        XCTAssertFalse(hildiz.words.isEmpty)

        let hurna = try await service.read(ReadRequest(
            runes: "ᚺᚢᚱᚾᚨ",
            pairing: "gem-pro.elder-futhark",
            maxCandidates: 10
        ))
        XCTAssertEqual(hurna.transliteration, "hurna")
        XCTAssertTrue(hurna.words.contains { !$0.candidates.isEmpty })
    }

    func testNameBuilderHlewagastizAndWulfaharjaz() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)

        let hlewagastiz = try await service.buildName(first: "hlewa", second: "gastiz", female: false)
        XCTAssertEqual(hlewagastiz.name, "Hlewagastiz")
        XCTAssertEqual(hlewagastiz.label, .attested)
        XCTAssertTrue(hlewagastiz.inscriptions.contains { $0.signum == "DR 12" })

        let wulfaharjaz = try await service.buildName(first: "wulfaz", second: "harjaz", female: false)
        XCTAssertEqual(wulfaharjaz.name, "Wulfaharjaz")
        XCTAssertEqual(wulfaharjaz.label, .new)

        let elements = try await service.nameElements()
        XCTAssertFalse(elements.firstElements.isEmpty)
        XCTAssertFalse(elements.secondElements.isEmpty)
    }

    func testVerseAlliterateAndRhymeHurna() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)

        let allit = try await service.alliterate(AlliterateRequest(word: "hurną", language: "gem-pro", limit: 20))
        XCTAssertEqual(allit.stave.kind, .consonant)
        XCTAssertEqual(allit.stave.value, "h")
        XCTAssertFalse(allit.hits.isEmpty)

        let rhyme = try await service.rhyme(RhymeRequest(word: "hurną", language: "gem-pro", limit: 20))
        XCTAssertEqual(rhyme.rime.nucleus, "u")
        XCTAssertEqual(rhyme.rime.coda, "rn")
        XCTAssertFalse(rhyme.hits.isEmpty)
    }
}

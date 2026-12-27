import Wurda
import WurdaDictionaryCore
import XCTest
@testable import ProtoGermanicDictionary

final class PartETests: XCTestCase {
    func testEnglishCountFormattingUsesCommaGrouping() {
        XCTAssertEqual(AppFormatting.formatCount(5764), "5,764")
        XCTAssertEqual(AppFormatting.formatCount(278), "278")
    }

    func testHurnaDescendantsHave37LanguagesAndVerbatimRomans() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let desc = try await service.descendants("gem-pro/hurna-1")
        XCTAssertEqual(desc.languageCount, 37)

        let mapped = AppFormatting.mapMergedDescendants(desc.nodes)
        func collectRomans(_ nodes: [MergedDescendant]) -> [String: String] {
            var map: [String: String] = [:]
            for node in nodes {
                for term in node.terms {
                    if let roman = term.roman {
                        map[term.term] = roman
                    }
                }
                for (k, v) in collectRomans(node.children) {
                    map[k] = v
                }
            }
            return map
        }
        let romans = collectRomans(desc.nodes)
        XCTAssertEqual(romans["ᚺᛟᚱᚾᚨ"], "horna")
        XCTAssertEqual(romans["𐌷𐌰𐌿𐍂𐌽"], "haurn")
        XCTAssertEqual(romans["האָרן"], "horn")
        XCTAssertFalse(mapped.isEmpty)
    }

    func testWordIndexBrowseGroupingAndFilter() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let bundle = await service.startupBundle()
        XCTAssertEqual(bundle.wordIndex.count, 5764)

        let allSections = WordIndexBrowsing.sections(from: bundle.wordIndex.entries, filter: .all, alphabet: ProtoGermanicConfig.current.alphabetConfig)
        let total = allSections.reduce(0) { $0 + $1.entries.count }
        XCTAssertEqual(total, 5764)
        XCTAssertTrue(allSections.contains { $0.letter == "h" })
        XCTAssertTrue(allSections.contains { $0.letter == "þ" })

        let nounSections = WordIndexBrowsing.sections(from: bundle.wordIndex.entries, filter: .noun, alphabet: ProtoGermanicConfig.current.alphabetConfig)
        let nounTotal = nounSections.reduce(0) { $0 + $1.entries.count }
        XCTAssertGreaterThan(nounTotal, 1000)
        XCTAssertLessThan(nounTotal, 5764)
    }

    func testWordOfTheDayIsDeterministicAndAttested() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let bundle = await service.startupBundle()
        let date = Date(timeIntervalSince1970: 1_798_070_400)
        let pick1 = try XCTUnwrap(FeaturedContent.pickWordOfTheDay(from: bundle.wordIndex, config: ProtoGermanicConfig.current, date: date))
        let pick2 = try XCTUnwrap(FeaturedContent.pickWordOfTheDay(from: bundle.wordIndex, config: ProtoGermanicConfig.current, date: date))
        XCTAssertEqual(pick1.id, pick2.id)
        XCTAssertTrue(pick1.attested)
        if case .attestedPool(_, let excluded) = ProtoGermanicConfig.current.wordOfTheDayStrategy {
            XCTAssertFalse(excluded.contains(pick1.id))
        } else {
            XCTFail("Expected attestedPool strategy")
        }
    }

    func testParadigmGridBuilderCoversMultipleWordKinds() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)

        let noun = try await service.paradigm("gem-pro/hurna-1")
        let nounGrid = ParadigmGridBuilder.build(rows: noun.rows)
        XCTAssertEqual(nounGrid.kind, .nominal)
        XCTAssertFalse(nounGrid.tables.isEmpty)

        let verbRes = try await service.search(SearchRequest(query: "tawjaną", language: "gem-pro", mode: .headword, limit: 5))
        let verbID = try XCTUnwrap(verbRes.hits.first(where: { $0.pos == "verb" })?.entryId)
        let verb = try await service.paradigm(verbID)
        let verbGrid = ParadigmGridBuilder.build(rows: verb.rows)
        XCTAssertEqual(verbGrid.kind, .verb)
        XCTAssertFalse(verbGrid.tables.isEmpty)

        let sparse = ParadigmGridBuilder.build(rows: [
            ParadigmRow(slot: "custom_slot", forms: [
                ParadigmForm(form: "ek", origin: "generated", runeKeys: [], label: Label(kind: .reconstructed, inscriptions: [], checkedAgainst: nil)),
            ]),
        ])
        XCTAssertEqual(sparse.kind, .other)
        XCTAssertEqual(sparse.leftover.count, 1)
    }

    func testInscriptionDetailDR12FormatsAndLinksHurna() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let dr12 = try await service.inscription("DR 12")
        XCTAssertEqual(dr12.signum, "DR 12")
        let place = AppFormatting.formatDetailFindPlace(signum: dr12.signum, findPlace: dr12.object.findPlace)
        XCTAssertTrue(place.contains("Denmark"))
        XCTAssertTrue(dr12.tokens.contains { $0.links.contains { $0.entry == "gem-pro/hurna-1" } })
        XCTAssertEqual(ProtoGermanicConfig.current.inscriptionsCredit, "Based on the Scandinavian Runic-text Database, Uppsala University (ODbL)")
    }
}

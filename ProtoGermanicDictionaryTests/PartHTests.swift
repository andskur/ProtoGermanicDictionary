import Darwin
import Foundation
import Wurda
import WurdaDictionaryCore
import XCTest
@testable import ProtoGermanicDictionary

final class PartHTests: XCTestCase {
    private func loadService() throws -> EngineService {
        try EngineService.loadFromBundle(config: ProtoGermanicConfig.current, bundle: .main, subdirectory: "Packs")
    }

    func testIssueReportURLPrefillsOnlyEntryID() {
        let baseURL = IssueReportURL.build(baseURLString: ProtoGermanicConfig.current.issueReportBaseURLString)
        XCTAssertEqual(baseURL.absoluteString, "https://github.com/wurdanet/wurda-lexicon-data/issues/new")

        let url = IssueReportURL.build(baseURLString: ProtoGermanicConfig.current.issueReportBaseURLString, entryID: "gem-pro:hurną:noun")
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        XCTAssertEqual(components?.scheme, "https")
        XCTAssertEqual(components?.host, "github.com")
        XCTAssertEqual(components?.path, "/wurdanet/wurda-lexicon-data/issues/new")

        let items = Dictionary(uniqueKeysWithValues: (components?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(Set(items.keys), Set(["title", "body"]))
        XCTAssertTrue(items["title"]?.contains("gem-pro:hurną:noun") ?? false)
        XCTAssertTrue(items["body"]?.contains("gem-pro:hurną:noun") ?? false)
        XCTAssertFalse(items["body"]?.localizedCaseInsensitiveContains("iphone") ?? true)
        XCTAssertFalse(items["body"]?.localizedCaseInsensitiveContains("ios") ?? true)
    }

    func testInscriptionsListMatchesPackCountAndIncludesDR12() async throws {
        let service = try loadService()
        let expectedCount = await service.startupBundle().metadata.inscriptionCount
        let result = try await service.inscriptions()
        XCTAssertEqual(result.inscriptions.count, expectedCount)
        XCTAssertEqual(result.inscriptions.count, 278)
        XCTAssertTrue(result.inscriptions.contains { $0.signum == "DR 12" })
    }

    func testPerformanceAndMemoryMetrics() async throws {
        let clock = ContinuousClock()
        let packStart = clock.now
        let service = try loadService()
        let packDuration = packStart.duration(to: clock.now)
        let packMs = Double(packDuration.components.seconds) * 1000.0
            + Double(packDuration.components.attoseconds) / 1e15

        let queries = ["horn", "stone", "wolf", "hurną", "stainaz", "hrabnaz", "dagaz", "water", "sun", "ek"]
        var durationsMs: [Double] = []
        for q in queries {
            for _ in 0..<3 {
                let start = clock.now
                let res = try await service.search(SearchRequest(
                    query: q,
                    language: "gem-pro",
                    mode: .auto,
                    limit: 40,
                    typos: true,
                    attestedOnly: false
                ))
                let elapsed = start.duration(to: clock.now)
                let ms = Double(elapsed.components.seconds) * 1000.0
                    + Double(elapsed.components.attoseconds) / 1e15
                durationsMs.append(ms)
                XCTAssertFalse(res.hits.isEmpty, "Expected hits for query '\(q)'")
            }
        }
        durationsMs.sort()
        let medianMs = durationsMs[durationsMs.count / 2]
        let p95Index = min(durationsMs.count - 1, Int(Double(durationsMs.count) * 0.95))
        let p95Ms = durationsMs[p95Index]

        var vmInfo = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let kr = withUnsafeMutablePointer(to: &vmInfo) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), intPtr, &count)
            }
        }
        let footprintMB = kr == KERN_SUCCESS ? Double(vmInfo.phys_footprint) / (1024.0 * 1024.0) : -1.0

        let report = String(
            format: "WURDA-METRICS: pack_open_ms=%.2f search_median_ms=%.2f search_p95_ms=%.2f phys_footprint_mb=%.2f",
            packMs,
            medianMs,
            p95Ms,
            footprintMB
        )
        print(report)
        XCTAssertLessThan(packMs, 10_000)
        XCTAssertLessThan(p95Ms, 1_000)
    }

    func testPrivacyManifestIsBundledAndValid() throws {
        guard let url = Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy") else {
            return XCTFail("PrivacyInfo.xcprivacy must be bundled in the app")
        }
        let data = try Data(contentsOf: url)
        let raw = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        guard let dict = raw as? [String: Any] else {
            return XCTFail("PrivacyInfo.xcprivacy root must be a dictionary")
        }
        XCTAssertEqual(dict["NSPrivacyTracking"] as? Bool, false)
        XCTAssertEqual((dict["NSPrivacyTrackingDomains"] as? [String]) ?? ["non-empty"], [])
        XCTAssertEqual((dict["NSPrivacyCollectedDataTypes"] as? [[String: Any]])?.count, 0)

        let apiTypes = (dict["NSPrivacyAccessedAPITypes"] as? [[String: Any]]) ?? []
        var byCategory: [String: Set<String>] = [:]
        for item in apiTypes {
            if let cat = item["NSPrivacyAccessedAPIType"] as? String,
               let reasons = item["NSPrivacyAccessedAPITypeReasons"] as? [String] {
                byCategory[cat] = Set(reasons)
            }
        }
        XCTAssertEqual(byCategory["NSPrivacyAccessedAPICategoryUserDefaults"], Set(["CA92.1"]))
        XCTAssertEqual(byCategory["NSPrivacyAccessedAPICategoryFileTimestamp"], Set(["C617.1"]))
    }

    func testFormatRuneNotesIsPlainEnglish() async throws {
        let service = try loadService()

        let hurna = try await service.write(WriteRequest(
            textOrId: "hurną",
            pairing: "gem-pro.elder-futhark",
            separator: .space,
            direction: nil,
            maxAlternatives: 0,
            trace: true
        ))
        XCTAssertEqual(
            AppFormatting.formatRuneNotes(from: hurna),
            ["ą is written ᚨ, because nasal vowels are written like oral ones."]
        )

        let ek = try await service.write(WriteRequest(
            textOrId: "ek",
            pairing: "gem-pro.elder-futhark",
            separator: .space,
            direction: nil,
            maxAlternatives: 0,
            trace: true
        ))
        XCTAssertEqual(
            AppFormatting.formatRuneNotes(from: ek),
            ["Each sound has its usual rune."]
        )

        let words = ["handuz", "mannz", "tungǭ", "stainaz", "swestēr", "kwemaną", "dagaz", "þankijaną"]
        for word in words {
            let res = try await service.write(WriteRequest(
                textOrId: word,
                pairing: "gem-pro.elder-futhark",
                separator: .space,
                direction: nil,
                maxAlternatives: 0,
                trace: true
            ))
            let notes = AppFormatting.formatRuneNotes(from: res)
            XCTAssertFalse(notes.isEmpty, "Expected at least one note for \(word)")
            for note in notes {
                XCTAssertFalse(note.contains("elder."), "Engine code leaked in \(word): \(note)")
                XCTAssertFalse(note.contains("->"), "Arrow leaked in \(word): \(note)")
                XCTAssertFalse(note.contains(":nasal"), "Feature tag leaked in \(word): \(note)")
                XCTAssertFalse(note.contains(":long"), "Feature tag leaked in \(word): \(note)")
                XCTAssertFalse(note.contains("matched as"), "Matcher note leaked in \(word): \(note)")
            }
        }
    }

    func testRundataCleaningAcrossAll278Inscriptions() async throws {
        let service = try loadService()
        let forbidden: Set<Character> = Set("()[]<>^|¶{}°¬÷·:×¤'+§")

        // Specific regressions
        let dr12 = try await service.inscription("DR 12")
        XCTAssertEqual(AppFormatting.cleanRundataText(dr12.transliteration), "ek hlewagastiz holtijaz horna tawido")
        let ekToken = try XCTUnwrap(dr12.tokens.first { !$0.links.isEmpty && $0.raw.contains("ek") })
        XCTAssertEqual(AppFormatting.cleanInscriptionToken(ekToken), "ek")

        let hurnaAtts = try await service.attestations("hurną").attestations
        let kj50 = try XCTUnwrap(hurnaAtts.first { $0.signum == "N KJ50" })
        XCTAssertEqual(AppFormatting.cleanAttestationForm(kj50), "horna")

        // Exhaustive check across all 278 inscriptions
        let list = try await service.inscriptions().inscriptions
        XCTAssertEqual(list.count, 278)

        for summary in list {
            let detail = try await service.inscription(summary.id)
            let cleaned = AppFormatting.cleanRundataText(detail.transliteration)
            XCTAssertFalse(cleaned.isEmpty, "Cleaned transliteration unexpectedly empty for \(detail.signum)")
            for ch in cleaned {
                XCTAssertFalse(forbidden.contains(ch), "Forbidden editorial mark '\(ch)' remained in \(detail.signum): \(cleaned)")
            }

            let rawWithoutSections = detail.transliteration.replacingOccurrences(of: #"§[A-Z]+"#, with: "", options: .regularExpression)
            let rawLetters = rawWithoutSections.unicodeScalars.filter { CharacterSet.letters.contains($0) }.map { $0 }
            let cleanLetters = cleaned.unicodeScalars.filter { CharacterSet.letters.contains($0) }.map { $0 }
            XCTAssertEqual(cleanLetters, rawLetters, "Letter sequence changed for \(detail.signum)")

            for token in detail.tokens where !token.links.isEmpty {
                let cleanTok = AppFormatting.cleanInscriptionToken(token)
                XCTAssertFalse(cleanTok.isEmpty, "Empty cleaned linked token for \(detail.signum)")
                for ch in cleanTok {
                    XCTAssertFalse(forbidden.contains(ch), "Forbidden editorial mark '\(ch)' remained in token '\(cleanTok)' on \(detail.signum)")
                }
            }
        }
    }

    func testEarlyInscriptionRunesNotesAndReasons() async throws {
        let service = try loadService()
        let list = try await service.inscriptions().inscriptions
        XCTAssertEqual(list.count, 278)

        let dr12 = try await service.inscription("DR 12")
        XCTAssertFalse((dr12.runes ?? "").isEmpty)
        XCTAssertFalse((dr12.runesNote ?? "").isEmpty)

        let dr207 = try await service.inscription("DR 207")
        XCTAssertFalse((dr207.runes ?? "").isEmpty)
        XCTAssertFalse((dr207.runesNote ?? "").isEmpty)

        var foundStarRuneWithNote = false
        for summary in list where summary.transliteration.contains("A") {
            let detail = try await service.inscription(summary.id)
            if (detail.runes ?? "").contains("ᛡ") && !(detail.runesNote ?? "").isEmpty {
                foundStarRuneWithNote = true
                break
            }
        }
        XCTAssertTrue(foundStarRuneWithNote, "Expected at least one early inscription with capital A rendered as ᛡ and a runesNote")

        let noCertain = try XCTUnwrap(list.first { $0.runesReason == "no_certain_runes" })
        XCTAssertNil(noCertain.runes)
        XCTAssertEqual(AppFormatting.formatNoRunesReason(noCertain.runesReason), "No rune is read with certainty.")
    }
}

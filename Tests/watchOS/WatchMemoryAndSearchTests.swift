import Darwin
import Foundation
import Wurda
import WurdaDictionaryCore
import WurdaDictionaryWatch
import XCTest
@testable import ProtoGermanicDictionaryWatch

final class WatchMemoryAndSearchTests: XCTestCase {
    private static func physFootprintMB() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        guard kr == KERN_SUCCESS else { return -1 }
        return Double(info.phys_footprint) / (1024.0 * 1024.0)
    }

    private static func availableMemoryMB() -> Double {
        Double(os_proc_available_memory()) / (1024.0 * 1024.0)
    }

    func testWatchPackLaunchMemoryAndWolfSearch() async throws {
        let beforeMB = Self.physFootprintMB()
        let availBeforeMB = Self.availableMemoryMB()

        let loadStart = CFAbsoluteTimeGetCurrent()
        let service = try await Task.detached(priority: .userInitiated) {
            try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        }.value
        let loadMs = (CFAbsoluteTimeGetCurrent() - loadStart) * 1000.0

        let afterLoadMB = Self.physFootprintMB()
        let availAfterLoadMB = Self.availableMemoryMB()
        let bundle = await service.startupBundle()
        XCTAssertEqual(bundle.metadata.entryCount, bundle.wordIndex.count)

        let searchStart = CFAbsoluteTimeGetCurrent()
        let wolfResult = try await service.search(SearchRequest(
            query: "wolf",
            language: ProtoGermanicConfig.current.languageCode,
            mode: .auto,
            limit: 25,
            typos: true,
            attestedOnly: false
        ))
        let searchMs = (CFAbsoluteTimeGetCurrent() - searchStart) * 1000.0
        let afterSearchMB = Self.physFootprintMB()

        let displayLemmas = wolfResult.hits.map {
            AppFormatting.displayLemma($0.lemma, label: $0.label)
        }
        let expectedWolfWords = ["*wulfaz", "*frekô", "*wargaz", "*wulbī", "*wulgī", "*warginī"]
        for expected in expectedWolfWords {
            XCTAssertTrue(
                displayLemmas.contains(expected),
                "Expected wolf search to contain \(expected); got \(displayLemmas)"
            )
        }

        let entryStart = CFAbsoluteTimeGetCurrent()
        let hurnaResult = try await service.entry(EntryRequest(
            idOrLemma: "gem-pro/hurna-1",
            language: ProtoGermanicConfig.current.languageCode,
            withRunes: true
        ))
        let entryMs = (CFAbsoluteTimeGetCurrent() - entryStart) * 1000.0
        let afterEntryMB = Self.physFootprintMB()
        let availAfterEntryMB = Self.availableMemoryMB()

        guard case .found(let hurna) = hurnaResult else {
            return XCTFail("Expected EntryResult.found for gem-pro/hurna-1, got \(hurnaResult)")
        }
        XCTAssertEqual(hurna.label.kind, LabelKind.attested)
        XCTAssertFalse(hurna.attestations?.isEmpty ?? true)

        let wotd = FeaturedContent.pickWordOfTheDay(from: bundle.wordIndex, config: ProtoGermanicConfig.current)
        XCTAssertNotNil(wotd)

        let hurnaRunes = hurna.runes?.text ?? "nil"
        let hurnaLabel = String(describing: hurna.label.kind)
        let hurnaAttCount = hurna.attestations?.count ?? 0
        let hurnaWriteLabel = hurna.runes.map { String(describing: $0.label.kind) } ?? "nil"
        let hurnaWriteTranslit = hurna.runes?.transliteration ?? "nil"

        print(String(format: "WATCH_BENCH: before_mb=%.2f avail_before_mb=%.2f", beforeMB, availBeforeMB))
        print(String(format: "WATCH_BENCH: load_ms=%.1f after_load_mb=%.2f avail_after_load_mb=%.2f", loadMs, afterLoadMB, availAfterLoadMB))
        print(String(format: "WATCH_BENCH: wolf_search_ms=%.1f hits=%d after_search_mb=%.2f", searchMs, wolfResult.hits.count, afterSearchMB))
        print("WATCH_BENCH: wolf_lemmas=\(displayLemmas.joined(separator: ", "))")
        print(String(format: "WATCH_BENCH: hurna_entry_ms=%.1f after_entry_mb=%.2f avail_after_entry_mb=%.2f", entryMs, afterEntryMB, availAfterEntryMB))
        print("WATCH_BENCH: hurna_runes=\(hurnaRunes) translit=\(hurnaWriteTranslit) label=\(hurnaLabel) write_label=\(hurnaWriteLabel) atts=\(hurnaAttCount)")
        print("WATCH_BENCH: wotd=\(wotd?.id ?? "nil") (\(wotd?.lemma ?? "nil"))")

        XCTAssertLessThan(loadMs, 5_000, "Pack load took too long on Watch: \(loadMs) ms")
        XCTAssertLessThan(searchMs, 2_000, "Wolf search took too long on Watch: \(searchMs) ms")
        XCTAssertLessThan(entryMs, 2_000, "Entry lookup took too long on Watch: \(entryMs) ms")
        if beforeMB > 0 && afterLoadMB > 0 {
            XCTAssertLessThan(
                afterLoadMB - beforeMB,
                45.0,
                "Pack load memory delta exceeded budget: \(afterLoadMB - beforeMB) MB"
            )
        }
    }
}

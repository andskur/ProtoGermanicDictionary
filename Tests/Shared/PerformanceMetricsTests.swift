import Darwin
import Foundation
import Wurda
import WurdaDictionaryCore
import XCTest
@testable import ProtoGermanicDictionary

final class PerformanceMetricsTests: XCTestCase {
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

    func testIOSPackLaunchMemoryAndSearchBench() async throws {
        let beforeMB = Self.physFootprintMB()
        let loadStart = CFAbsoluteTimeGetCurrent()
        let service = try await Task.detached(priority: .userInitiated) {
            try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        }.value
        let loadMs = (CFAbsoluteTimeGetCurrent() - loadStart) * 1000.0
        let afterLoadMB = Self.physFootprintMB()

        let searchStart = CFAbsoluteTimeGetCurrent()
        let wolfResult = try await service.search(SearchRequest(
            query: "wolf",
            language: ProtoGermanicConfig.current.languageCode,
            mode: .auto,
            limit: 25,
            typos: true,
            attestedOnly: false
        ))
        let wolfSearchMs = (CFAbsoluteTimeGetCurrent() - searchStart) * 1000.0

        let hurnaSearchStart = CFAbsoluteTimeGetCurrent()
        let hurnaSearch = try await service.search(SearchRequest(
            query: "hurna",
            language: ProtoGermanicConfig.current.languageCode,
            mode: .auto,
            limit: 25,
            typos: true,
            attestedOnly: false
        ))
        let hurnaSearchMs = (CFAbsoluteTimeGetCurrent() - hurnaSearchStart) * 1000.0

        let entryStart = CFAbsoluteTimeGetCurrent()
        let hurnaResult = try await service.entry(EntryRequest(
            idOrLemma: "gem-pro/hurna-1",
            language: ProtoGermanicConfig.current.languageCode,
            withRunes: true
        ))
        let entryMs = (CFAbsoluteTimeGetCurrent() - entryStart) * 1000.0
        let afterEntryMB = Self.physFootprintMB()

        guard case .found = hurnaResult else {
            return XCTFail("Expected gem-pro/hurna-1 to load")
        }
        XCTAssertFalse(wolfResult.hits.isEmpty)
        XCTAssertFalse(hurnaSearch.hits.isEmpty)

        print(String(format: "IOS_BENCH: before_mb=%.2f load_ms=%.1f after_load_mb=%.2f wolf_search_ms=%.1f hurna_search_ms=%.1f hurna_entry_ms=%.1f after_entry_mb=%.2f",
                     beforeMB, loadMs, afterLoadMB, wolfSearchMs, hurnaSearchMs, entryMs, afterEntryMB))

        XCTAssertLessThan(loadMs, 5_000)
        XCTAssertLessThan(wolfSearchMs, 2_000)
        XCTAssertLessThan(hurnaSearchMs, 2_000)
        XCTAssertLessThan(entryMs, 2_000)
    }
}

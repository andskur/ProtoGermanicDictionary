import Darwin
import Foundation
import Wurda
import XCTest
@testable import ProtoGermanicDictionary

final class PartHTests: XCTestCase {
    private func loadService() throws -> EngineService {
        try EngineService.loadFromBundle(bundle: .main, subdirectory: "Packs")
    }

    func testIssueReportURLPrefillsOnlyEntryID() {
        let baseURL = IssueReportURL.build()
        XCTAssertEqual(baseURL.absoluteString, "https://github.com/andskur/wurda-lexicon-data/issues/new")

        let url = IssueReportURL.build(entryID: "gem-pro:hurną:noun")
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        XCTAssertEqual(components?.scheme, "https")
        XCTAssertEqual(components?.host, "github.com")
        XCTAssertEqual(components?.path, "/andskur/wurda-lexicon-data/issues/new")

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
}

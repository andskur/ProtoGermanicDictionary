import AppKit
import Darwin
import SwiftUI
import Wurda
import WurdaDictionaryCore
import WurdaDictionaryMac
import XCTest
@testable import ProtoGermanicDictionaryMac

final class MacQualityAndMetricsTests: XCTestCase {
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

    @MainActor
    func testAllNineSidebarSectionsAndReviewFollowUps() throws {
        let suiteName = "wurda.mac.quality.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let model = MacAppModel(config: ProtoGermanicConfig.current, defaults: defaults)
        XCTAssertEqual(model.availableItems.count, 9)

        for section in model.availableItems {
            model.selectedSection = section
            XCTAssertEqual(model.selectedSection, section)
        }

        // Switching from Runes to Drafts clears stale activeToolRunes.
        model.selectedSection = .runes
        model.activeToolRunes = "ᚺᚢᚱᚾᚨ"
        model.selectedSection = .drafts
        XCTAssertNil(model.activeToolRunes)

        // Pressing Find in Carved in runes must not leave pendingFocusSearch set for Words.
        model.selectedSection = .carvedInRunes
        model.triggerFind()
        XCTAssertFalse(model.pendingFocusSearch)
        model.selectedSection = .words
        model.triggerFind()
        XCTAssertTrue(model.pendingFocusSearch)
        model.selectedSection = .names
        XCTAssertFalse(model.pendingFocusSearch)

        // Navigation history back/forward.
        model.selectedSection = .words
        model.wordsHistory.open(.word("gem-pro/hurna-1"))
        model.wordsHistory.open(.word("gem-pro/wulfaz-1"))
        model.goBack()
        XCTAssertEqual(model.wordsHistory.current, .word("gem-pro/hurna-1"))
        model.goForward()
        XCTAssertEqual(model.wordsHistory.current, .word("gem-pro/wulfaz-1"))

        // Import rejects oversized file before reading into memory.
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("wurda-mac-import-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let bigFile = tempDir.appendingPathComponent("too-big.json")
        let bigData = Data(repeating: 0x20, count: ExportPayload.maxImportBytes + 64)
        try bigData.write(to: bigFile)

        switch MacSavedDataPanels.readValidatedImportData(from: bigFile) {
        case .success:
            XCTFail("Expected oversized import file to be rejected")
        case .failure(let message):
            XCTAssertTrue(message.contains("too large"))
            XCTAssertTrue(message.contains("Nothing was changed"))
        }
    }

    @MainActor
    func testMacViewsRenderLightAndDarkWithoutCrash() async {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("wurda-mac-render-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let appState = AppState(
            config: ProtoGermanicConfig.current,
            savedDataURL: dir.appendingPathComponent(ProtoGermanicConfig.current.savedDataFileName),
            syncStateURL: dir.appendingPathComponent(ProtoGermanicConfig.current.syncStateFileName)
        )
        let suiteName = "wurda.mac.render.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let macModel = MacAppModel(config: ProtoGermanicConfig.current, defaults: defaults)

        await appState.startIfNeeded()
        guard case .ready(let metadata) = appState.phase else {
            return XCTFail("Expected appState to reach .ready phase")
        }

        for appearanceName in [NSAppearance.Name.aqua, NSAppearance.Name.darkAqua] {
            let appearance = NSAppearance(named: appearanceName)
            let views: [AnyView] = [
                AnyView(MacMainWindowView(appState: appState, macModel: macModel, metadata: metadata)),
                AnyView(MacRunesView(appState: appState, macModel: macModel)),
                AnyView(MacNamesView(appState: appState, macModel: macModel)),
                AnyView(MacVerseView(appState: appState, macModel: macModel)),
                AnyView(MacSavedWordsView(appState: appState, macModel: macModel)),
                AnyView(MacCompareView(appState: appState, macModel: macModel)),
                AnyView(MacDraftsView(appState: appState, macModel: macModel)),
                AnyView(MacAboutWindowView(config: ProtoGermanicConfig.current, metadata: metadata)),
            ]
            for view in views {
                let host = NSHostingView(rootView: view)
                host.appearance = appearance
                host.frame = NSRect(x: 0, y: 0, width: 1200, height: 800)
                host.layoutSubtreeIfNeeded()
                XCTAssertGreaterThan(host.bounds.width, 0)
            }
        }
    }

    func testMacPackLaunchMemoryAndSearchBench() async throws {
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

        print(String(format: "MAC_BENCH: before_mb=%.2f load_ms=%.1f after_load_mb=%.2f wolf_search_ms=%.1f hurna_search_ms=%.1f hurna_entry_ms=%.1f after_entry_mb=%.2f",
                     beforeMB, loadMs, afterLoadMB, wolfSearchMs, hurnaSearchMs, entryMs, afterEntryMB))

        XCTAssertLessThan(loadMs, 5_000)
        XCTAssertLessThan(wolfSearchMs, 2_000)
        XCTAssertLessThan(hurnaSearchMs, 2_000)
        XCTAssertLessThan(entryMs, 2_000)
    }
}

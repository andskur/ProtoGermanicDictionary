import Foundation
import WurdaDictionaryCore
import XCTest
#if os(iOS)
@testable import ProtoGermanicDictionary
#elseif os(macOS)
@testable import ProtoGermanicDictionaryMac
#elseif os(watchOS)
@testable import ProtoGermanicDictionaryWatch
#endif

final class SavedWordsSyncTests: XCTestCase {
    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("wurda-sync-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func testBothOfflineWithDifferentChanges() {
        var base = SavedWordsSyncState()
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/a-1", savedAt: "2026-12-01T10:00:00.000Z", in: &base, nowMs: 1_000)
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/b-1", savedAt: "2026-12-01T10:01:00.000Z", in: &base, nowMs: 2_000)

        var phone = base
        var watch = base

        // Offline on iPhone: remove A, save C
        SavedWordsSyncEngine.recordRemove(entryId: "gem-pro/a-1", in: &phone, nowMs: 3_000)
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/c-1", savedAt: "2026-12-01T10:02:00.000Z", in: &phone, nowMs: 3_100)

        // Offline on Watch: save D
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/d-1", savedAt: "2026-12-01T10:03:00.000Z", in: &watch, nowMs: 3_200)

        let phoneMerged = SavedWordsSyncEngine.merge(local: phone, remote: watch)
        let watchMerged = SavedWordsSyncEngine.merge(local: watch, remote: phone)
        XCTAssertEqual(phoneMerged, watchMerged)

        let words = SavedWordsSyncEngine.materializeSavedWords(from: phoneMerged, existingOrder: [])
        XCTAssertEqual(Set(words.map(\.entryId)), ["gem-pro/b-1", "gem-pro/c-1", "gem-pro/d-1"])
    }

    func testRemovalOnOneSideDoesNotComeBack() {
        var phone = SavedWordsSyncState()
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/hurna-1", savedAt: "2026-12-01T10:00:00.000Z", in: &phone, nowMs: 1_000)
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/wulfaz-1", savedAt: "2026-12-01T10:01:00.000Z", in: &phone, nowMs: 1_100)

        var watch = phone
        // Remove on Watch
        SavedWordsSyncEngine.recordRemove(entryId: "gem-pro/hurna-1", in: &watch, nowMs: 2_000)

        // Merge on iPhone, then sync back to Watch
        let phoneAfter = SavedWordsSyncEngine.merge(local: phone, remote: watch)
        let watchAfter = SavedWordsSyncEngine.merge(local: watch, remote: phoneAfter)

        XCTAssertEqual(phoneAfter, watchAfter)
        let ids = SavedWordsSyncEngine.materializeSavedWords(from: phoneAfter, existingOrder: []).map(\.entryId)
        XCTAssertEqual(ids, ["gem-pro/wulfaz-1"])
        XCTAssertEqual(phoneAfter.entries["gem-pro/hurna-1"]?.state, .removed)
    }

    func testFirstPairingWithWordsOnBothSidesKeepsAll() {
        var phone = SavedWordsSyncState()
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/hrabnaz-1", savedAt: "2026-12-01T09:00:00.000Z", in: &phone, nowMs: 1_000)
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/hurna-1", savedAt: "2026-12-01T09:05:00.000Z", in: &phone, nowMs: 2_000)

        var watch = SavedWordsSyncState()
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/wulfaz-1", savedAt: "2026-12-01T09:02:00.000Z", in: &watch, nowMs: 1_500)
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/hunaga-1", savedAt: "2026-12-01T09:10:00.000Z", in: &watch, nowMs: 2_500)

        let merged = SavedWordsSyncEngine.merge(local: phone, remote: watch)
        let ids = Set(SavedWordsSyncEngine.materializeSavedWords(from: merged, existingOrder: []).map(\.entryId))
        XCTAssertEqual(ids, ["gem-pro/hrabnaz-1", "gem-pro/hurna-1", "gem-pro/wulfaz-1", "gem-pro/hunaga-1"])
    }

    func testReinstalledWatchAppNeverDeletesPhoneWords() {
        var phone = SavedWordsSyncState()
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/hrabnaz-1", savedAt: "2026-12-01T09:00:00.000Z", in: &phone, nowMs: 1_000)
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/hurna-1", savedAt: "2026-12-01T09:01:00.000Z", in: &phone, nowMs: 1_100)

        // Freshly reinstalled Watch app starts empty
        let emptyWatch = SavedWordsSyncEngine.reconcileLocal(savedWords: [], syncState: SavedWordsSyncState(), nowMs: 5_000)
        XCTAssertTrue(emptyWatch.isEmpty)

        let phoneAfterEmptySync = SavedWordsSyncEngine.merge(local: phone, remote: emptyWatch)
        XCTAssertEqual(
            Set(SavedWordsSyncEngine.materializeSavedWords(from: phoneAfterEmptySync, existingOrder: []).map(\.entryId)),
            ["gem-pro/hrabnaz-1", "gem-pro/hurna-1"]
        )

        // Reinstalled Watch saves one word before receiving iPhone context
        var watchWithNew = emptyWatch
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/wulfaz-1", savedAt: "2026-12-02T10:00:00.000Z", in: &watchWithNew, nowMs: 6_000)
        let bothMerged = SavedWordsSyncEngine.merge(local: phone, remote: watchWithNew)
        XCTAssertEqual(
            Set(SavedWordsSyncEngine.materializeSavedWords(from: bothMerged, existingOrder: []).map(\.entryId)),
            ["gem-pro/hrabnaz-1", "gem-pro/hurna-1", "gem-pro/wulfaz-1"]
        )
    }

    func testConflictNewestWinsAndTieKeepsSaved() {
        var state = SavedWordsSyncState()
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/x-1", savedAt: "2026-12-01T10:00:00.000Z", in: &state, nowMs: 1_000)

        var removedLater = state
        SavedWordsSyncEngine.recordRemove(entryId: "gem-pro/x-1", in: &removedLater, nowMs: 2_000)
        XCTAssertEqual(SavedWordsSyncEngine.merge(local: state, remote: removedLater).entries["gem-pro/x-1"]?.state, .removed)

        var reSavedEvenLater = removedLater
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/x-1", savedAt: "2026-12-01T10:05:00.000Z", in: &reSavedEvenLater, nowMs: 3_000)
        XCTAssertEqual(SavedWordsSyncEngine.merge(local: removedLater, remote: reSavedEvenLater).entries["gem-pro/x-1"]?.state, .saved)

        // Exact timestamp tie prefers saved
        let savedTie = SavedWordsSyncState(entries: [
            "gem-pro/t-1": SavedWordSyncEntry(entryId: "gem-pro/t-1", state: .saved, updatedAtMs: 5_000, savedAt: "2026-12-01T10:00:00.000Z"),
        ])
        let removedTie = SavedWordsSyncState(entries: [
            "gem-pro/t-1": SavedWordSyncEntry(entryId: "gem-pro/t-1", state: .removed, updatedAtMs: 5_000, savedAt: nil),
        ])
        XCTAssertEqual(SavedWordsSyncEngine.merge(local: savedTie, remote: removedTie).entries["gem-pro/t-1"]?.state, .saved)
        XCTAssertEqual(SavedWordsSyncEngine.merge(local: removedTie, remote: savedTie).entries["gem-pro/t-1"]?.state, .saved)
    }

    @MainActor
    func testExportFormatUnchangedAndDraftsIsolated() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let savedURL = dir.appendingPathComponent(ProtoGermanicConfig.current.savedDataFileName)
        let syncURL = dir.appendingPathComponent(ProtoGermanicConfig.current.syncStateFileName)

        let state = AppState(config: ProtoGermanicConfig.current, savedDataURL: savedURL, syncStateURL: syncURL)
        state.toggleSaved("gem-pro/hrabnaz-1")
        state.toggleSaved("gem-pro/hurna-1")
        let draft = state.createDraft(name: "Horn draft")
        state.removeSaved("gem-pro/hurna-1")

        let exportData = try state.exportJSONData()
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: exportData) as? [String: Any])
        XCTAssertEqual(Set(json.keys), ["drafts", "exportedAt", "format", "savedWords", "version"])
        let exportText = String(decoding: exportData, as: UTF8.self)
        XCTAssertFalse(exportText.contains("updatedAtMs"))
        XCTAssertFalse(exportText.contains("removed"))
        XCTAssertFalse(exportText.contains("gem-pro/hurna-1"))

        // Remote sync adds a word and removes nothing from drafts
        var remote = SavedWordsSyncState()
        SavedWordsSyncEngine.recordSave(entryId: "gem-pro/wulfaz-1", savedAt: "2026-12-01T12:00:00.000Z", in: &remote, nowMs: SavedWordsSyncEngine.currentTimeMs() + 5_000)
        _ = state.applyRemoteSavedWordsSync(remote)

        XCTAssertEqual(Set(state.savedWords.map(\.entryId)), ["gem-pro/hrabnaz-1", "gem-pro/wulfaz-1"])
        XCTAssertEqual(state.drafts.map(\.id), [draft.id])

        // Separate sync file holds the tombstone for hurna-1
        let reloadedSync = SavedWordsSyncStore.load(from: syncURL)
        XCTAssertEqual(reloadedSync.entries["gem-pro/hurna-1"]?.state, .removed)

        // Upgrade from 2.0.0: saved file exists, sync file missing -> reconcile creates entries
        let upgradeDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: upgradeDir) }
        let upgradeSavedURL = upgradeDir.appendingPathComponent(ProtoGermanicConfig.current.savedDataFileName)
        let upgradeSyncURL = upgradeDir.appendingPathComponent(ProtoGermanicConfig.current.syncStateFileName)
        SavedDataStore.save(
            SavedDataStore.PersistedState(
                savedWords: [SavedWordRecord(entryId: "gem-pro/hunaga-1", savedAt: "2026-12-01T08:00:00.000Z")],
                drafts: [DraftRecord(name: "Legacy draft")]
            ),
            to: upgradeSavedURL
        )
        let upgraded = AppState(config: ProtoGermanicConfig.current, savedDataURL: upgradeSavedURL, syncStateURL: upgradeSyncURL)
        XCTAssertEqual(upgraded.savedWords.map(\.entryId), ["gem-pro/hunaga-1"])
        XCTAssertEqual(upgraded.savedWordsSyncState.entries["gem-pro/hunaga-1"]?.state, .saved)
        XCTAssertEqual(upgraded.drafts.count, 1)
    }

    func testSavedWordsFooterCopy() {
        XCTAssertEqual(
            SavedWordsFooterCopy.text(isPhone: true),
            "Saved words stay on your iPhone and Apple Watch. There is no account."
        )
        XCTAssertEqual(
            SavedWordsFooterCopy.text(isPhone: false),
            "Saved words stay on this device. There is no account."
        )
    }

    func testPruneTombstonesRemovesOnlyOldRemovedEntriesWhenAboveThreshold() {
        let nowMs: Int64 = 1_800_000_000_000
        let oldMs = nowMs - Int64(200) * 86_400_000
        let recentMs = nowMs - Int64(10) * 86_400_000

        var entries: [String: SavedWordSyncEntry] = [
            "gem-pro/keep-saved": SavedWordSyncEntry(
                entryId: "gem-pro/keep-saved",
                state: .saved,
                updatedAtMs: oldMs,
                savedAt: "2025-01-01T00:00:00.000Z"
            ),
            "gem-pro/old-removed": SavedWordSyncEntry(
                entryId: "gem-pro/old-removed",
                state: .removed,
                updatedAtMs: oldMs,
                savedAt: nil
            ),
            "gem-pro/recent-removed": SavedWordSyncEntry(
                entryId: "gem-pro/recent-removed",
                state: .removed,
                updatedAtMs: recentMs,
                savedAt: nil
            ),
        ]
        for i in 0..<400 {
            entries["gem-pro/recent-\(i)"] = SavedWordSyncEntry(
                entryId: "gem-pro/recent-\(i)",
                state: .removed,
                updatedAtMs: recentMs,
                savedAt: nil
            )
        }

        let state = SavedWordsSyncState(entries: entries)
        let pruned = SavedWordsSyncEngine.pruneTombstones(in: state, olderThanDays: 180, nowMs: nowMs, minTombstoneCount: 400)
        XCTAssertNotNil(pruned.entries["gem-pro/keep-saved"])
        XCTAssertNil(pruned.entries["gem-pro/old-removed"])
        XCTAssertNotNil(pruned.entries["gem-pro/recent-removed"])

        let untouched = SavedWordsSyncEngine.pruneTombstones(in: state, olderThanDays: 180, nowMs: nowMs, minTombstoneCount: 500)
        XCTAssertNotNil(untouched.entries["gem-pro/old-removed"])
    }
}

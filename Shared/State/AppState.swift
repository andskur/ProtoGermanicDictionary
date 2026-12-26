import Foundation
import Observation

/// Root observable app state coordinating optional platform startup hooks and background pack loading.
@MainActor
@Observable
public final class AppState {
    public enum LoadPhase: Equatable, Sendable {
        case loading
        case ready(LoadedPackMetadata)
        case failed(PackStartupError)
    }

    public private(set) var phase: LoadPhase = .loading
    public private(set) var engine: EngineService?
    public private(set) var wordIndex: WordIndex?
    public var savedWords: [SavedWordRecord] = []
    public var drafts: [DraftRecord] = []
    public private(set) var savedWordsSyncState: SavedWordsSyncState = SavedWordsSyncState()
    public var lastDraftNotice: String?
    public var onSavedWordsSyncStateChanged: (@MainActor (SavedWordsSyncState) -> Void)?

    private var didRunStartup = false
    private let onBeforeFirstLoad: (@MainActor () -> Void)?
    private let savedDataURL: URL?
    private let syncStateURL: URL?

    public init(
        onBeforeFirstLoad: (@MainActor () -> Void)? = nil,
        savedDataURL: URL? = SavedDataStore.defaultFileURL(),
        syncStateURL: URL? = SavedWordsSyncStore.defaultFileURL()
    ) {
        self.onBeforeFirstLoad = onBeforeFirstLoad
        self.savedDataURL = savedDataURL
        self.syncStateURL = syncStateURL
        let loaded = SavedDataStore.load(from: savedDataURL)
        self.savedWords = loaded.savedWords
        self.drafts = loaded.drafts
        let loadedSync = SavedWordsSyncStore.load(from: syncStateURL)
        let reconciled = SavedWordsSyncEngine.reconcileLocal(savedWords: loaded.savedWords, syncState: loadedSync)
        self.savedWordsSyncState = reconciled
        if reconciled != loadedSync {
            SavedWordsSyncStore.save(reconciled, to: syncStateURL)
        }
    }

    private func persistSavedData() {
        SavedDataStore.save(SavedDataStore.PersistedState(savedWords: savedWords, drafts: drafts), to: savedDataURL)
    }

    private func persistSyncState() {
        SavedWordsSyncStore.save(savedWordsSyncState, to: syncStateURL)
        onSavedWordsSyncStateChanged?(savedWordsSyncState)
    }

    public func isSaved(_ entryID: String) -> Bool {
        savedWords.contains { $0.entryId == entryID }
    }

    public func toggleSaved(_ entryID: String) {
        if let idx = savedWords.firstIndex(where: { $0.entryId == entryID }) {
            savedWords.remove(at: idx)
            SavedWordsSyncEngine.recordRemove(entryId: entryID, in: &savedWordsSyncState)
        } else {
            let record = SavedWordRecord(entryId: entryID)
            savedWords.append(record)
            SavedWordsSyncEngine.recordSave(entryId: entryID, savedAt: record.savedAt, in: &savedWordsSyncState)
        }
        persistSavedData()
        persistSyncState()
    }

    public func removeSaved(_ entryID: String) {
        let hadWord = savedWords.contains { $0.entryId == entryID }
        savedWords.removeAll { $0.entryId == entryID }
        if hadWord || savedWordsSyncState.entries[entryID]?.state == .saved {
            SavedWordsSyncEngine.recordRemove(entryId: entryID, in: &savedWordsSyncState)
            persistSavedData()
            persistSyncState()
        }
    }

    /// Merges a remote saved-words sync snapshot using Last-Write-Wins + tombstones.
    /// Drafts are never modified. Returns the resulting merged sync state.
    @discardableResult
    public func applyRemoteSavedWordsSync(_ remote: SavedWordsSyncState) -> SavedWordsSyncState {
        let merged = SavedWordsSyncEngine.merge(local: savedWordsSyncState, remote: remote)
        let nextWords = SavedWordsSyncEngine.materializeSavedWords(from: merged, existingOrder: savedWords)
        let syncChanged = (merged != savedWordsSyncState)
        let wordsChanged = (nextWords != savedWords)
        if syncChanged {
            savedWordsSyncState = merged
            SavedWordsSyncStore.save(merged, to: syncStateURL)
        }
        if wordsChanged {
            savedWords = nextWords
            persistSavedData()
        }
        return merged
    }

    @discardableResult
    public func createDraft(name: String = "New draft") -> DraftRecord {
        let draft = DraftRecord(name: name)
        drafts.insert(draft, at: 0)
        persistSavedData()
        return draft
    }

    public func updateDraft(_ draft: DraftRecord) {
        var updated = draft
        updated.updatedAt = SavedDataStore.isoNow()
        if let idx = drafts.firstIndex(where: { $0.id == draft.id }) {
            drafts[idx] = updated
        } else {
            drafts.insert(updated, at: 0)
        }
        persistSavedData()
    }

    public func removeDraft(_ draftID: String) {
        drafts.removeAll { $0.id == draftID }
        persistSavedData()
    }

    public func stageFormForDraft(entryID: String, lemma: String, form: String, slot: String?) {
        var target = drafts.first ?? createDraft(name: "My draft")
        target.items.append(.entry(
            id: "item-\(UUID().uuidString.lowercased())",
            entryId: entryID,
            form: form,
            slot: slot,
            lineBreakAfter: false
        ))
        updateDraft(target)
        let slotText = slot.map { " (\($0))" } ?? ""
        lastDraftNotice = "Added \(form)\(slotText) from \(lemma) to \u{201C}\(target.name.isEmpty ? "draft" : target.name)\u{201D}."
    }

    public func importJSONData(_ data: Data) -> ImportOutcome {
        let outcome = SavedDataStore.parseAndMergeImport(
            rawData: data,
            currentWords: savedWords,
            currentDrafts: drafts
        )
        if case .success(let nextWords, let nextDrafts, _) = outcome {
            let previousIDs = Set(savedWords.map(\.entryId))
            savedWords = nextWords
            drafts = nextDrafts
            var syncChanged = false
            for word in nextWords where !previousIDs.contains(word.entryId) {
                SavedWordsSyncEngine.recordSave(entryId: word.entryId, savedAt: word.savedAt, in: &savedWordsSyncState)
                syncChanged = true
            }
            persistSavedData()
            if syncChanged {
                persistSyncState()
            }
        }
        return outcome
    }

    public func exportJSONData() throws -> Data {
        try SavedDataStore.serializeExport(savedWords: savedWords, drafts: drafts)
    }

    /// Runs once on first launch: cleans up legacy v1.0 Core Data storage,
    /// then opens and verifies signed data packs off the main thread.
    public func startIfNeeded() async {
        guard !didRunStartup else { return }
        didRunStartup = true
        await loadPacks()
    }

    /// Retries pack verification and loading off the main thread.
    public func loadPacks() async {
        phase = .loading
        onBeforeFirstLoad?()

        let result: Result<EngineService, PackStartupError> = await Task.detached(priority: .userInitiated) {
            do {
                let service = try EngineService.loadFromBundle()
                return .success(service)
            } catch let error as PackStartupError {
                return .failure(error)
            } catch {
                return .failure(.packOpenFailed(error.localizedDescription))
            }
        }.value

        switch result {
        case .success(let service):
            let bundle = await service.startupBundle()
            engine = service
            wordIndex = bundle.wordIndex
            phase = .ready(bundle.metadata)
        case .failure(let error):
            engine = nil
            wordIndex = nil
            phase = .failed(error)
        }
    }
}

import Foundation
import Observation

/// Root five-tab identifiers for the iPhone and iPad app.
public enum AppTab: String, CaseIterable, Identifiable, Sendable {
    case words = "Words"
    case runes = "Runes"
    case verse = "Verse"
    case saved = "Saved"
    case more = "More"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .words: return "text.book.closed"
        case .runes: return "character.textbox"
        case .verse: return "text.alignleft"
        case .saved: return "bookmark"
        case .more: return "ellipsis.circle"
        }
    }
}

/// Root observable app state coordinating legacy cleanup and background pack startup.
@MainActor
@Observable
public final class AppState {
    public enum LoadPhase: Equatable, Sendable {
        case loading
        case ready(LoadedPackMetadata)
        case failed(PackStartupError)
    }

    public var selectedTab: AppTab = .words
    public private(set) var phase: LoadPhase = .loading
    public private(set) var engine: EngineService?
    public private(set) var wordIndex: WordIndex?
    public var savedWords: [SavedWordRecord] = []
    public var drafts: [DraftRecord] = []
    public var lastDraftNotice: String?

    private var didRunStartup = false

    public init() {
        let loaded = SavedDataStore.load()
        self.savedWords = loaded.savedWords
        self.drafts = loaded.drafts
    }

    private func persistSavedData() {
        SavedDataStore.save(SavedDataStore.PersistedState(savedWords: savedWords, drafts: drafts))
    }

    public func isSaved(_ entryID: String) -> Bool {
        savedWords.contains { $0.entryId == entryID }
    }

    public func toggleSaved(_ entryID: String) {
        if let idx = savedWords.firstIndex(where: { $0.entryId == entryID }) {
            savedWords.remove(at: idx)
        } else {
            savedWords.append(SavedWordRecord(entryId: entryID))
        }
        persistSavedData()
    }

    public func removeSaved(_ entryID: String) {
        savedWords.removeAll { $0.entryId == entryID }
        persistSavedData()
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
            savedWords = nextWords
            drafts = nextDrafts
            persistSavedData()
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
        LegacyStoreCleanup.run()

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

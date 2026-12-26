import Foundation

/// Per-entry saved word sync state kept outside `wurda-saved-v1.json` and the
/// export file so that the JSON export format never changes.
public struct SavedWordSyncEntry: Codable, Equatable, Sendable {
    public enum State: String, Codable, Equatable, Sendable {
        case saved
        case removed
    }

    public let entryId: String
    public let state: State
    public let updatedAtMs: Int64
    public let savedAt: String?

    public init(
        entryId: String,
        state: State,
        updatedAtMs: Int64,
        savedAt: String?
    ) {
        self.entryId = entryId
        self.state = state
        self.updatedAtMs = updatedAtMs
        self.savedAt = savedAt
    }
}

public struct SavedWordsSyncState: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var version: Int
    public var entries: [String: SavedWordSyncEntry]

    public init(
        version: Int = Self.currentVersion,
        entries: [String: SavedWordSyncEntry] = [:]
    ) {
        self.version = version
        self.entries = entries
    }

    public var isEmpty: Bool {
        entries.isEmpty
    }
}

public enum SavedWordsSyncStore {
    public static let fileName = "wurda-saved-sync-v1.json"

    public static func defaultFileURL(fileManager: FileManager = .default) -> URL? {
        guard let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return appSupport.appendingPathComponent(fileName)
    }

    public static func load(from url: URL? = defaultFileURL()) -> SavedWordsSyncState {
        guard let url, let data = try? Data(contentsOf: url) else {
            return SavedWordsSyncState()
        }
        return SavedWordsSyncEngine.decodePayload(data) ?? SavedWordsSyncState()
    }

    public static func save(_ state: SavedWordsSyncState, to url: URL? = defaultFileURL()) {
        guard let url else { return }
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        guard let data = SavedWordsSyncEngine.encodePayload(state) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

/// Pure, deterministic Last-Write-Wins + tombstone merge engine for syncing
/// saved words between iPhone and Apple Watch without a server.
public enum SavedWordsSyncEngine {
    public static func currentTimeMs() -> Int64 {
        Int64(Date().timeIntervalSince1970 * 1000.0)
    }

    /// Parses an ISO-8601 timestamp string into epoch milliseconds, if valid.
    public static func parseTimestampMs(_ isoString: String) -> Int64? {
        let withFrac = ISO8601DateFormatter()
        withFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFrac.date(from: isoString) {
            return Int64(date.timeIntervalSince1970 * 1000.0)
        }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let date = plain.date(from: isoString) {
            return Int64(date.timeIntervalSince1970 * 1000.0)
        }
        return nil
    }

    /// Ensures every currently saved word has a `.saved` entry in `syncState`
    /// without inventing tombstones for missing entries (safe for fresh installs,
    /// reinstalled Watch apps, and upgrades from 2.0.0).
    public static func reconcileLocal(
        savedWords: [SavedWordRecord],
        syncState: SavedWordsSyncState,
        nowMs: Int64 = currentTimeMs()
    ) -> SavedWordsSyncState {
        var next = syncState
        next.version = SavedWordsSyncState.currentVersion
        for word in savedWords {
            if let existing = next.entries[word.entryId], existing.state == .saved {
                continue
            }
            let ts = parseTimestampMs(word.savedAt) ?? nowMs
            let nextTs = max(ts, (next.entries[word.entryId]?.updatedAtMs ?? 0) + 1)
            next.entries[word.entryId] = SavedWordSyncEntry(
                entryId: word.entryId,
                state: .saved,
                updatedAtMs: nextTs,
                savedAt: word.savedAt
            )
        }
        return next
    }

    public static func recordSave(
        entryId: String,
        savedAt: String,
        in state: inout SavedWordsSyncState,
        nowMs: Int64 = currentTimeMs()
    ) {
        let existingTs = state.entries[entryId]?.updatedAtMs ?? 0
        let nextTs = max(nowMs, existingTs + 1)
        state.version = SavedWordsSyncState.currentVersion
        state.entries[entryId] = SavedWordSyncEntry(
            entryId: entryId,
            state: .saved,
            updatedAtMs: nextTs,
            savedAt: savedAt
        )
    }

    public static let defaultTombstoneRetentionDays: Int = 180
    public static let defaultPruneThreshold: Int = 400

    /// Prunes old `.removed` tombstones only when total removed entries exceed `minTombstoneCount`.
    /// Never removes `.saved` entries.
    public static func pruneTombstones(
        in state: SavedWordsSyncState,
        olderThanDays days: Int = defaultTombstoneRetentionDays,
        nowMs: Int64 = currentTimeMs(),
        minTombstoneCount: Int = defaultPruneThreshold
    ) -> SavedWordsSyncState {
        let removedCount = state.entries.values.reduce(0) { $0 + ($1.state == .removed ? 1 : 0) }
        guard removedCount > minTombstoneCount else { return state }
        let cutoffMs = nowMs - Int64(days) * 86_400_000
        let kept = state.entries.filter { _, entry in
            entry.state == .saved || entry.updatedAtMs >= cutoffMs
        }
        return SavedWordsSyncState(version: SavedWordsSyncState.currentVersion, entries: kept)
    }

    public static func recordRemove(
        entryId: String,
        in state: inout SavedWordsSyncState,
        nowMs: Int64 = currentTimeMs()
    ) {
        let existingTs = state.entries[entryId]?.updatedAtMs ?? 0
        let nextTs = max(nowMs, existingTs + 1)
        state.version = SavedWordsSyncState.currentVersion
        state.entries[entryId] = SavedWordSyncEntry(
            entryId: entryId,
            state: .removed,
            updatedAtMs: nextTs,
            savedAt: nil
        )
        state = pruneTombstones(in: state, nowMs: nowMs)
    }

    /// Commutative, associative, idempotent merge of local and remote sync states.
    /// - Union of all entry IDs
    /// - Higher `updatedAtMs` wins
    /// - On exact timestamp tie, `.saved` wins over `.removed`
    /// - If both `.saved` at the exact same timestamp, smaller `savedAt` wins
    public static func merge(
        local: SavedWordsSyncState,
        remote: SavedWordsSyncState
    ) -> SavedWordsSyncState {
        var mergedEntries: [String: SavedWordSyncEntry] = [:]
        let allKeys = Set(local.entries.keys).union(remote.entries.keys)
        for key in allKeys {
            switch (local.entries[key], remote.entries[key]) {
            case (let l?, nil):
                mergedEntries[key] = l
            case (nil, let r?):
                mergedEntries[key] = r
            case (let l?, let r?):
                if l.updatedAtMs > r.updatedAtMs {
                    mergedEntries[key] = l
                } else if r.updatedAtMs > l.updatedAtMs {
                    mergedEntries[key] = r
                } else if l.state != r.state {
                    mergedEntries[key] = (l.state == .saved) ? l : r
                } else if l.state == .saved {
                    let lDate = l.savedAt ?? ""
                    let rDate = r.savedAt ?? ""
                    mergedEntries[key] = (lDate <= rDate) ? l : r
                } else {
                    mergedEntries[key] = l
                }
            case (nil, nil):
                break
            }
        }
        return pruneTombstones(
            in: SavedWordsSyncState(version: SavedWordsSyncState.currentVersion, entries: mergedEntries)
        )
    }

    /// Builds the ordered `SavedWordRecord` list from the merged sync state.
    /// Preserves existing local order for words that remain saved, drops removed
    /// words, and appends newly arrived saved words sorted by `savedAt` then `entryId`.
    public static func materializeSavedWords(
        from state: SavedWordsSyncState,
        existingOrder: [SavedWordRecord]
    ) -> [SavedWordRecord] {
        var result: [SavedWordRecord] = []
        var included = Set<String>()

        for record in existingOrder {
            guard let entry = state.entries[record.entryId], entry.state == .saved else {
                continue
            }
            if included.insert(record.entryId).inserted {
                result.append(SavedWordRecord(
                    entryId: record.entryId,
                    savedAt: record.savedAt
                ))
            }
        }

        let newEntries = state.entries.values
            .filter { $0.state == .saved && !included.contains($0.entryId) }
            .sorted { a, b in
                let aDate = a.savedAt ?? ""
                let bDate = b.savedAt ?? ""
                if aDate != bDate { return aDate < bDate }
                return a.entryId < b.entryId
            }

        for entry in newEntries {
            let savedAt = entry.savedAt ?? SavedDataStore.isoNow()
            result.append(SavedWordRecord(entryId: entry.entryId, savedAt: savedAt))
        }
        return result
    }

    public static func encodePayload(_ state: SavedWordsSyncState) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(state)
    }

    public static func decodePayload(_ data: Data) -> SavedWordsSyncState? {
        guard let decoded = try? JSONDecoder().decode(SavedWordsSyncState.self, from: data),
              decoded.version == SavedWordsSyncState.currentVersion else {
            return nil
        }
        return decoded
    }
}

public enum SavedWordsFooterCopy {
    public static func text(isPhone: Bool) -> String {
        if isPhone {
            return "Saved words stay on your iPhone and Apple Watch. There is no account."
        }
        return "Saved words stay on this device. There is no account."
    }
}

import Foundation

/// Removes legacy storage left behind by version 1.0 of the app.
///
/// Only the old Core Data SQLite store files (`ProtoGermanicDictionary.sqlite*`)
/// and the `isDataLoaded` flag in `UserDefaults` are removed. Everything else
/// in Application Support and UserDefaults is left untouched.
public enum LegacyStoreCleanup {
    public static let legacyDefaultsKey = "isDataLoaded"
    public static let legacyStoreFileNames = [
        "ProtoGermanicDictionary.sqlite",
        "ProtoGermanicDictionary.sqlite-wal",
        "ProtoGermanicDictionary.sqlite-shm",
    ]

    public struct CleanupResult: Equatable, Sendable {
        public let removedFiles: [String]
        public let removedDefaultsKey: Bool

        public var didRemoveAnything: Bool {
            !removedFiles.isEmpty || removedDefaultsKey
        }
    }

    /// Removes the legacy Core Data store files from Application Support and
    /// deletes the `isDataLoaded` flag from `UserDefaults`.
    @discardableResult
    public static func run(
        fileManager: FileManager = .default,
        applicationSupportURL: URL? = nil,
        userDefaults: UserDefaults = .standard
    ) -> CleanupResult {
        var removedFiles: [String] = []
        let appSupport = applicationSupportURL ?? fileManager.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first

        if let appSupport {
            for name in legacyStoreFileNames {
                let fileURL = appSupport.appendingPathComponent(name)
                guard fileManager.fileExists(atPath: fileURL.path) else {
                    continue
                }
                do {
                    try fileManager.removeItem(at: fileURL)
                    removedFiles.append(name)
                } catch {
                    // Best-effort cleanup; do not block app launch on file removal.
                }
            }
        }

        let removedDefaultsKey: Bool
        if userDefaults.object(forKey: legacyDefaultsKey) != nil {
            userDefaults.removeObject(forKey: legacyDefaultsKey)
            removedDefaultsKey = true
        } else {
            removedDefaultsKey = false
        }

        return CleanupResult(
            removedFiles: removedFiles,
            removedDefaultsKey: removedDefaultsKey
        )
    }
}

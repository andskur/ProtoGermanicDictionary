import XCTest
@testable import ProtoGermanicDictionary

final class LegacyStoreCleanupTests: XCTestCase {
    func testRemovesOnlyLegacyCoreDataFilesAndIsDataLoadedFlag() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("wurda-cleanup-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let legacyFiles = [
            "ProtoGermanicDictionary.sqlite",
            "ProtoGermanicDictionary.sqlite-wal",
            "ProtoGermanicDictionary.sqlite-shm",
        ]
        for name in legacyFiles {
            let url = tempDir.appendingPathComponent(name)
            try Data("legacy".utf8).write(to: url)
        }

        let unrelatedFile = tempDir.appendingPathComponent("saved-words.json")
        try Data("{\"keep\":true}".utf8).write(to: unrelatedFile)

        let suiteName = "wurda-cleanup-defaults-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(true, forKey: "isDataLoaded")
        defaults.set("keep-me", forKey: "unrelatedPreference")

        let result = LegacyStoreCleanup.run(
            applicationSupportURL: tempDir,
            userDefaults: defaults
        )

        XCTAssertEqual(Set(result.removedFiles), Set(legacyFiles))
        XCTAssertTrue(result.removedDefaultsKey)
        for name in legacyFiles {
            XCTAssertFalse(FileManager.default.fileExists(atPath: tempDir.appendingPathComponent(name).path))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: unrelatedFile.path))
        XCTAssertNil(defaults.object(forKey: "isDataLoaded"))
        XCTAssertEqual(defaults.string(forKey: "unrelatedPreference"), "keep-me")
    }

    func testNoOpWhenNothingLegacyExists() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("wurda-cleanup-empty-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let suiteName = "wurda-cleanup-empty-defaults-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let result = LegacyStoreCleanup.run(
            applicationSupportURL: tempDir,
            userDefaults: defaults
        )

        XCTAssertFalse(result.didRemoveAnything)
        XCTAssertTrue(result.removedFiles.isEmpty)
        XCTAssertFalse(result.removedDefaultsKey)
    }
}

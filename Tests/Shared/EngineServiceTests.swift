import WurdaDictionaryCore
import XCTest
#if os(macOS)
@testable import ProtoGermanicDictionaryMac
#elseif os(watchOS)
@testable import ProtoGermanicDictionaryWatch
#else
@testable import ProtoGermanicDictionary
#endif

final class EngineServiceTests: XCTestCase {
    func testMissingPackThrowsClearError() {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("wurda-engine-missing-\(UUID().uuidString)", isDirectory: true)
        let missingLex = tempDir.appendingPathComponent("wurda-lexicon-missing.wpk")
        let missingIns = tempDir.appendingPathComponent("wurda-inscriptions-missing.wpk")

        XCTAssertThrowsError(
            try EngineService.loadFromFiles(
                lexiconURLs: [missingLex],
                inscriptionsURLs: [missingIns],
                wordIndexURL: nil
            )
        ) { error in
            guard let startupError = error as? PackStartupError else {
                return XCTFail("Expected PackStartupError, got \(error)")
            }
            XCTAssertFalse(startupError.title.isEmpty)
            XCTAssertFalse(startupError.message.isEmpty)
        }
    }

    func testBundlePacksOpenWithSignatureVerification() async throws {
        let service = try EngineService.loadFromBundle(config: ProtoGermanicConfig.current)
        let bundle = await service.startupBundle()
        XCTAssertGreaterThan(bundle.metadata.entryCount, 5000)
        XCTAssertEqual(bundle.wordIndex.count, bundle.metadata.entryCount)
        XCTAssertFalse(bundle.metadata.attributions.isEmpty)
    }
}

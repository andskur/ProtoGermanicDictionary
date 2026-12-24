import Foundation
import Observation
import WurdaDesignUI

/// Root observable app state coordinating legacy cleanup and background pack startup.
@MainActor
@Observable
public final class AppState {
    public enum LoadPhase: Equatable, Sendable {
        case loading
        case ready(LoadedPackMetadata)
        case failed(PackStartupError)
    }

    public var selectedTab: WurdaTab = .search
    public private(set) var phase: LoadPhase = .loading
    public private(set) var engine: EngineService?
    public private(set) var wordIndex: WordIndex?

    private var didRunStartup = false

    public init() {}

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

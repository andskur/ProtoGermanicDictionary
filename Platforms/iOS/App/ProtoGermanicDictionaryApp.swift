import SwiftUI
import WurdaDesign
import WurdaDesignUI

@main
struct ProtoGermanicDictionaryApp: App {
    @State private var appState = AppState(onBeforeFirstLoad: {
        LegacyStoreCleanup.run()
    })
    @State private var watchSyncBridge: WatchSavedWordsSyncBridge?

    init() {
        WurdaFonts.registerAll()
        WurdaNavigationAppearance.apply()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch appState.phase {
                case .loading:
                    VStack(spacing: 12) {
                        ProgressView()
                            .tint(WurdaColor.accent)
                        Text("Opening dictionary...")
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(WurdaColor.bgPage.ignoresSafeArea())

                case .ready(let metadata):
                    RootTabView(appState: appState, metadata: metadata)

                case .failed(let error):
                    PackErrorView(error: error) {
                        Task {
                            await appState.loadPacks()
                        }
                    }
                }
            }
            .task {
                if watchSyncBridge == nil {
                    let bridge = WatchSavedWordsSyncBridge(appState: appState)
                    bridge.start()
                    watchSyncBridge = bridge
                }
                await appState.startIfNeeded()
            }
        }
    }
}

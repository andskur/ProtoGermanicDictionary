import SwiftUI
import WurdaDesign

@main
struct ProtoGermanicDictionaryWatchApp: App {
    @State private var appState = AppState()
    @State private var syncBridge: WatchSavedWordsSyncBridge?

    init() {
        WurdaFonts.registerAll()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch appState.phase {
                case .loading:
                    VStack(spacing: 8) {
                        ProgressView()
                            .tint(WatchPalette.accent)
                        Text("Opening dictionary...")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WatchPalette.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black)

                case .ready(let metadata):
                    WatchRootView(appState: appState, metadata: metadata)

                case .failed(let error):
                    PackErrorView(error: error) {
                        Task {
                            await appState.loadPacks()
                        }
                    }
                    .preferredColorScheme(.dark)
                }
            }
            .task {
                if syncBridge == nil {
                    let bridge = WatchSavedWordsSyncBridge(appState: appState)
                    bridge.start()
                    syncBridge = bridge
                }
                await appState.startIfNeeded()
            }
        }
    }
}

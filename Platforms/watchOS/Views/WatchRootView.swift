import SwiftUI
import WurdaDesign
import WurdaDesignUI

struct WatchRunesData: Hashable, Sendable {
    let runes: String
    let transliteration: String
    let status: WurdaAttestationStatus
}

enum WatchRoute: Hashable {
    case search
    case saved
    case word(String)
    case runes(WatchRunesData)
    case about
}

struct WatchRootView: View {
    @Bindable var appState: AppState
    let metadata: LoadedPackMetadata
    @State private var path: [WatchRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            WatchTodayView(appState: appState)
                .navigationDestination(for: WatchRoute.self) { route in
                    switch route {
                    case .search:
                        WatchSearchView(appState: appState)
                    case .saved:
                        WatchSavedView(appState: appState)
                    case .word(let entryID):
                        WatchWordView(appState: appState, entryID: entryID)
                    case .runes(let data):
                        WatchRunesView(data: data)
                    case .about:
                        WatchAboutView(metadata: metadata)
                    }
                }
        }
        .preferredColorScheme(.dark)
        .tint(WatchPalette.accent)
    }
}

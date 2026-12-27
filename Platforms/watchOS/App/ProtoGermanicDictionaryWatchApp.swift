import SwiftUI
import WurdaDesign
import WurdaDictionaryCore
import WurdaDictionaryWatch

@main
struct ProtoGermanicDictionaryWatchApp: App {
    @State private var appState = AppState(config: ProtoGermanicConfig.current)

    init() {
        WurdaFonts.registerAll()
    }

    var body: some Scene {
        WindowGroup {
            WurdaDictionaryWatchRootView(appState: appState)
        }
    }
}

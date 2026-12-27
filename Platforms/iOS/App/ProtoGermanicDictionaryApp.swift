import SwiftUI
import WurdaDesign
import WurdaDesignUI
import WurdaDictionaryCore
import WurdaDictionaryIOS

@main
struct ProtoGermanicDictionaryApp: App {
    @State private var appState = AppState(
        config: ProtoGermanicConfig.current,
        onBeforeFirstLoad: {
            LegacyStoreCleanup.run()
        }
    )

    init() {
        WurdaFonts.registerAll()
        WurdaNavigationAppearance.apply()
        PadAppearance.applyIfNeeded(accent: ProtoGermanicConfig.current.accent)
    }

    var body: some Scene {
        WindowGroup {
            WurdaDictionaryIOSRootView(appState: appState)
        }
    }
}

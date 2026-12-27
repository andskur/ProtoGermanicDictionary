import SwiftUI
import WurdaDesign
import WurdaDictionaryCore
import WurdaDictionaryMac

@main
struct ProtoGermanicDictionaryMacApp: App {
    @Environment(\.openWindow) private var openWindow
    @State private var appState = AppState(config: ProtoGermanicConfig.current)
    @State private var macModel = MacAppModel(config: ProtoGermanicConfig.current)

    init() {
        WurdaFonts.registerAll()
    }

    private var loadedMetadata: LoadedPackMetadata? {
        if case .ready(let metadata) = appState.phase {
            return metadata
        }
        return nil
    }

    var body: some Scene {
        Window(ProtoGermanicConfig.current.appDisplayName, id: "main") {
            WurdaDictionaryMacRootView(appState: appState, macModel: macModel)
        }
        .defaultSize(
            width: WurdaDictionaryMacRootView.defaultWindowSize.width,
            height: WurdaDictionaryMacRootView.defaultWindowSize.height
        )
        .commands {
            WurdaDictionaryMacCommands(
                appState: appState,
                macModel: macModel,
                openAbout: { openWindow(id: "about") },
                openLabelsGuide: { openWindow(id: "labels-guide") },
                openDataLicences: { openWindow(id: "data-licences") }
            )
        }

        Window("About \(ProtoGermanicConfig.current.appDisplayName)", id: "about") {
            MacAboutWindowView(
                config: ProtoGermanicConfig.current,
                metadata: loadedMetadata,
                photoSummary: appState.photoSummary
            )
        }
        .windowResizability(.contentSize)

        Window("How to read the labels", id: "labels-guide") {
            MacLabelsGuideWindowView(config: ProtoGermanicConfig.current)
        }
        .defaultSize(width: 680, height: 640)

        Window("Data and licences", id: "data-licences") {
            MacDataLicencesWindowView(
                config: ProtoGermanicConfig.current,
                metadata: loadedMetadata,
                photoSummary: appState.photoSummary
            )
        }
        .defaultSize(width: 680, height: 660)
    }
}

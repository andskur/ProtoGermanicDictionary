import SwiftUI
import WurdaDesign
import WurdaDesignUI

/// Five-tab root navigation shell matching the approved iPhone app design.
public struct RootTabView: View {
    @Bindable var appState: AppState
    let metadata: LoadedPackMetadata

    public init(appState: AppState, metadata: LoadedPackMetadata) {
        self.appState = appState
        self.metadata = metadata
    }

    public var body: some View {
        TabView(selection: $appState.selectedTab) {
            SearchTabView(appState: appState, metadata: metadata)
                .tabItem {
                    Label(WurdaTab.search.rawValue, systemImage: WurdaTab.search.systemImage)
                }
                .tag(WurdaTab.search)

            RunesTabView(appState: appState)
                .tabItem {
                    Label {
                        Text(WurdaTab.runes.rawValue)
                    } icon: {
                        Image("TabRunes")
                    }
                }
                .tag(WurdaTab.runes)

            VerseTabView(appState: appState)
                .tabItem {
                    Label(WurdaTab.verse.rawValue, systemImage: WurdaTab.verse.systemImage)
                }
                .tag(WurdaTab.verse)

            SavedTabView(appState: appState)
                .tabItem {
                    Label(WurdaTab.saved.rawValue, systemImage: WurdaTab.saved.systemImage)
                }
                .tag(WurdaTab.saved)

            MoreTabView(appState: appState, metadata: metadata)
                .tabItem {
                    Label(WurdaTab.more.rawValue, systemImage: WurdaTab.more.systemImage)
                }
                .tag(WurdaTab.more)
        }
        .tint(WurdaColor.accent)
    }
}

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
            WordsTabView(appState: appState, metadata: metadata)
                .tabItem {
                    Label(AppTab.words.rawValue, systemImage: AppTab.words.systemImage)
                }
                .tag(AppTab.words)

            RunesTabView(appState: appState)
                .tabItem {
                    Label {
                        Text(AppTab.runes.rawValue)
                    } icon: {
                        Image("TabRunes")
                    }
                }
                .tag(AppTab.runes)

            VerseTabView(appState: appState)
                .tabItem {
                    Label(AppTab.verse.rawValue, systemImage: AppTab.verse.systemImage)
                }
                .tag(AppTab.verse)

            SavedTabView(appState: appState)
                .tabItem {
                    Label(AppTab.saved.rawValue, systemImage: AppTab.saved.systemImage)
                }
                .tag(AppTab.saved)

            MoreTabView(appState: appState, metadata: metadata)
                .tabItem {
                    Label(AppTab.more.rawValue, systemImage: AppTab.more.systemImage)
                }
                .tag(AppTab.more)
        }
        .tint(WurdaColor.accent)
        .onChange(of: appState.selectedTab) { _, _ in
            KeyboardDismissal.dismiss()
        }
    }
}

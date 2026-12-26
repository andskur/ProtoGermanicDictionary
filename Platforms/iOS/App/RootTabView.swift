import SwiftUI
import WurdaDesign
import WurdaDesignUI

/// Root five-tab identifiers for the iPhone and iPad app.
public enum AppTab: String, CaseIterable, Identifiable, Sendable {
    case words = "Words"
    case runes = "Runes"
    case verse = "Verse"
    case saved = "Saved"
    case more = "More"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .words: return "text.book.closed"
        case .runes: return "character.textbox"
        case .verse: return "text.alignleft"
        case .saved: return "bookmark"
        case .more: return "ellipsis.circle"
        }
    }
}

/// Five-tab root navigation shell matching the approved iPhone app design.
public struct RootTabView: View {
    @Bindable var appState: AppState
    let metadata: LoadedPackMetadata
    @State private var selectedTab: AppTab = .words

    public init(appState: AppState, metadata: LoadedPackMetadata) {
        self.appState = appState
        self.metadata = metadata
    }

    public var body: some View {
        TabView(selection: $selectedTab) {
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
        .onChange(of: selectedTab) { _, _ in
            KeyboardDismissal.dismiss()
        }
    }
}

import SwiftUI
import WurdaDesign

@main
struct ProtoGermanicDictionaryWatchApp: App {
    @State private var appState = AppState()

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
                            .tint(WurdaColor.accent)
                        Text("Opening dictionary...")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(WurdaColor.bgPage)

                case .ready(let metadata):
                    WatchFoundationView(appState: appState, metadata: metadata)

                case .failed(let error):
                    PackErrorView(error: error) {
                        Task {
                            await appState.loadPacks()
                        }
                    }
                }
            }
            .task {
                await appState.startIfNeeded()
            }
        }
    }
}

private struct WatchFoundationView: View {
    let appState: AppState
    let metadata: LoadedPackMetadata

    var body: some View {
        let wotd = appState.wordIndex.flatMap { FeaturedContent.pickWordOfTheDay(from: $0) }
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                Text(AppConfig.current.appDisplayName)
                    .font(WurdaTypography.small.weight(.semibold))
                    .foregroundStyle(WurdaColor.accent)

                if let wotd {
                    Text(wotd.lemma)
                        .font(WurdaTypography.lemmaList)
                        .foregroundStyle(WurdaColor.textPrimary)
                    if !wotd.gloss.isEmpty {
                        Text(wotd.gloss)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                    }
                }

                Text("\(AppFormatting.formatCount(metadata.entryCount)) words")
                    .font(WurdaTypography.label)
                    .foregroundStyle(WurdaColor.textMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, WurdaSpace.s2)
        }
        .background(WurdaColor.bgPage)
    }
}

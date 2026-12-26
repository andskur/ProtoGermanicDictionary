import SwiftUI
import WurdaDesign

@main
struct ProtoGermanicDictionaryMacApp: App {
    @State private var appState = AppState()

    init() {
        WurdaFonts.registerAll()
    }

    var body: some Scene {
        WindowGroup(AppConfig.current.appDisplayName) {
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
                    .background(WurdaColor.bgPage)

                case .ready(let metadata):
                    MacFoundationView(appState: appState, metadata: metadata)

                case .failed(let error):
                    PackErrorView(error: error) {
                        Task {
                            await appState.loadPacks()
                        }
                    }
                }
            }
            .frame(minWidth: 640, minHeight: 420)
            .task {
                await appState.startIfNeeded()
            }
        }
    }
}

private struct MacFoundationView: View {
    let appState: AppState
    let metadata: LoadedPackMetadata

    var body: some View {
        let wotd = appState.wordIndex.flatMap { FeaturedContent.pickWordOfTheDay(from: $0) }
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                Text(AppConfig.current.appDisplayName)
                    .font(WurdaTypography.title)
                    .foregroundStyle(WurdaColor.textPrimary)

                Text("Lexicon \(metadata.lexiconVersion) (\(AppFormatting.formatCount(metadata.entryCount)) words) \u{00B7} Inscriptions \(metadata.inscriptionsVersion) (\(AppFormatting.formatCount(metadata.inscriptionCount)))")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)

                if let wotd {
                    VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                        Text("Word of the day")
                            .font(WurdaTypography.sectionHeading)
                            .foregroundStyle(WurdaColor.textMuted)
                        Text(wotd.lemma)
                            .font(WurdaTypography.headwordCompact)
                            .foregroundStyle(WurdaColor.textPrimary)
                        if !wotd.gloss.isEmpty {
                            Text(wotd.gloss)
                                .font(WurdaTypography.body)
                                .foregroundStyle(WurdaColor.textSecondary)
                        }
                    }
                    .padding(WurdaSpace.s5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(WurdaColor.bgCard)
                    .clipShape(RoundedRectangle(cornerRadius: WurdaRadius.card))
                }

                VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                    Text(AppConfig.current.wiktionaryCreditShort)
                    Text(AppConfig.current.inscriptionsCredit)
                }
                .font(WurdaTypography.small)
                .foregroundStyle(WurdaColor.textMuted)
            }
            .padding(WurdaSpace.s6)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(WurdaColor.bgPage)
    }
}

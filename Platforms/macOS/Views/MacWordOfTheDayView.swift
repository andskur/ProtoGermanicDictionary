import SwiftUI
import WurdaDesign

public struct MacWordOfTheDayView: View {
    @Bindable var appState: AppState
    @Bindable var macModel: MacAppModel

    public init(appState: AppState, macModel: MacAppModel) {
        self.appState = appState
        self.macModel = macModel
    }

    private var defaultWordID: String? {
        guard let index = appState.wordIndex else { return nil }
        return FeaturedContent.pickWordOfTheDay(from: index)?.id ?? index.entries.first?.id
    }

    public var body: some View {
        Group {
            switch macModel.wotdHistory.current {
            case .word(let id):
                WordPageView(
                    appState: appState,
                    entryIDOrLemma: id,
                    allowTwoColumns: true,
                    onOpenWord: { next in macModel.wotdHistory.open(.word(next)) },
                    onOpenInscription: { next in macModel.wotdHistory.open(.inscription(next)) },
                    onOpenDescendants: { desc in macModel.wotdHistory.open(.descendants(desc)) },
                    onLoadedDetail: { detail in macModel.updateLoadedWord(detail) }
                )
            case .inscription(let id):
                InscriptionPageView(
                    appState: appState,
                    idOrSignum: id,
                    maxWidth: 920,
                    onOpenWord: { next in macModel.wotdHistory.open(.word(next)) },
                    onLoadedInscription: { title, runes in
                        macModel.updateLoadedInscription(title: title, runes: runes)
                    }
                )
            case .descendants(let desc):
                DescendantsPageView(
                    appState: appState,
                    entryID: desc.entryID,
                    lemma: desc.lemma,
                    gloss: desc.gloss,
                    attested: desc.attested,
                    maxWidth: 920
                )
            case nil:
                ProgressView("Loading word of the day...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(WurdaColor.bgPage)
        .onAppear {
            if let defaultWordID {
                macModel.wotdHistory.seedIfEmpty(.word(defaultWordID))
            }
        }
    }
}

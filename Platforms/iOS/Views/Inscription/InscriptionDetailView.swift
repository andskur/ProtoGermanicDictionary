import SwiftUI
import UIKit
import WurdaDesign

public struct InscriptionDetailView: View {
    @Bindable var appState: AppState
    let idOrSignum: String
    private let isSplitDetailRoot: Bool
    private let onOpenWord: ((String) -> Void)?
    @State private var pushWordRoute: WordRoute?

    public init(
        appState: AppState,
        idOrSignum: String,
        isSplitDetailRoot: Bool = false,
        onOpenWord: ((String) -> Void)? = nil
    ) {
        self.appState = appState
        self.idOrSignum = idOrSignum
        self.isSplitDetailRoot = isSplitDetailRoot
        self.onOpenWord = onOpenWord
    }

    public var body: some View {
        Group {
            if isSplitDetailRoot {
                baseView
                    .toolbar(.hidden, for: .navigationBar)
            } else {
                baseView
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
    }

    private var baseView: some View {
        InscriptionPageView(
            appState: appState,
            idOrSignum: idOrSignum,
            maxWidth: UIDevice.current.userInterfaceIdiom == .pad ? 900 : 700,
            onOpenWord: { entryID in
                KeyboardDismissal.dismiss()
                if let onOpenWord {
                    onOpenWord(entryID)
                } else {
                    pushWordRoute = WordRoute(idOrLemma: entryID)
                }
            }
        )
        .background(WurdaColor.bgPage.ignoresSafeArea())
        .navigationDestination(item: $pushWordRoute) { route in
            WordDetailView(appState: appState, entryIDOrLemma: route.idOrLemma)
        }
        .onAppear {
            KeyboardDismissal.dismiss()
        }
    }
}

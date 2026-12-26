import SwiftUI
import UIKit
import WurdaDesign

public struct InscriptionDetailView: View {
    @Bindable var appState: AppState
    let idOrSignum: String
    private let onOpenWord: ((String) -> Void)?
    @State private var pushWordRoute: WordRoute?

    public init(
        appState: AppState,
        idOrSignum: String,
        onOpenWord: ((String) -> Void)? = nil
    ) {
        self.appState = appState
        self.idOrSignum = idOrSignum
        self.onOpenWord = onOpenWord
    }

    public var body: some View {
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
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $pushWordRoute) { route in
            WordDetailView(appState: appState, entryIDOrLemma: route.idOrLemma)
        }
        .onAppear {
            KeyboardDismissal.dismiss()
        }
    }
}

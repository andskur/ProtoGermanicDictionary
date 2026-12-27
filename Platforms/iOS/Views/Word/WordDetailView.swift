import SwiftUI
import UIKit
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct WordDetailView: View {
    @Bindable var appState: AppState
    let entryIDOrLemma: String
    private let isSplitDetailRoot: Bool
    private let onOpenWord: ((String) -> Void)?
    private let onOpenInscription: ((String) -> Void)?
    private let onOpenDescendants: ((DescendantsRoute) -> Void)?

    @State private var loadedDetail: EntryDetail?
    @State private var pushWordRoute: WordRoute?
    @State private var pushInscriptionRoute: InscriptionRoute?
    @State private var pushDescendantsRoute: DescendantsRoute?

    public init(
        appState: AppState,
        entryIDOrLemma: String,
        isSplitDetailRoot: Bool = false,
        onOpenWord: ((String) -> Void)? = nil,
        onOpenInscription: ((String) -> Void)? = nil,
        onOpenDescendants: ((DescendantsRoute) -> Void)? = nil
    ) {
        self.appState = appState
        self.entryIDOrLemma = entryIDOrLemma
        self.isSplitDetailRoot = isSplitDetailRoot
        self.onOpenWord = onOpenWord
        self.onOpenInscription = onOpenInscription
        self.onOpenDescendants = onOpenDescendants
    }

    public var body: some View {
        Group {
            if isSplitDetailRoot {
                baseWordPage
                    .toolbar(.hidden, for: .navigationBar)
            } else {
                baseWordPage
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        if let detail = loadedDetail {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button {
                                    appState.toggleSaved(detail.id)
                                } label: {
                                    Label(
                                        appState.isSaved(detail.id) ? "Saved" : "Save",
                                        systemImage: appState.isSaved(detail.id) ? "bookmark.fill" : "bookmark"
                                    )
                                    .labelStyle(.titleAndIcon)
                                    .font(WurdaTypography.bodySemibold)
                                    .foregroundStyle(WurdaColor.accent)
                                }
                                .wurdaPointerHover()
                            }
                        }
                    }
            }
        }
    }

    private var baseWordPage: some View {
        WordPageView(
            appState: appState,
            entryIDOrLemma: entryIDOrLemma,
            allowTwoColumns: UIDevice.current.userInterfaceIdiom == .pad,
            showsInlineSaveButton: isSplitDetailRoot,
            onOpenWord: { id in
                KeyboardDismissal.dismiss()
                if let onOpenWord {
                    onOpenWord(id)
                } else {
                    pushWordRoute = WordRoute(idOrLemma: id)
                }
            },
            onOpenInscription: { id in
                KeyboardDismissal.dismiss()
                if let onOpenInscription {
                    onOpenInscription(id)
                } else {
                    pushInscriptionRoute = InscriptionRoute(idOrSignum: id)
                }
            },
            onOpenDescendants: { route in
                KeyboardDismissal.dismiss()
                if let onOpenDescendants {
                    onOpenDescendants(route)
                } else {
                    pushDescendantsRoute = route
                }
            },
            onLoadedDetail: { detail in
                loadedDetail = detail
            }
        )
        .background(WurdaColor.bgPage.ignoresSafeArea())
        .navigationDestination(item: $pushWordRoute) { route in
            WordDetailView(appState: appState, entryIDOrLemma: route.idOrLemma)
        }
        .navigationDestination(item: $pushInscriptionRoute) { route in
            InscriptionDetailView(appState: appState, idOrSignum: route.idOrSignum)
        }
        .navigationDestination(item: $pushDescendantsRoute) { route in
            DescendantsDetailView(
                appState: appState,
                entryID: route.entryID,
                lemma: route.lemma,
                gloss: route.gloss,
                attested: route.attested
            )
        }
        .onAppear {
            KeyboardDismissal.dismiss()
        }
    }
}

import SwiftUI
import UIKit
import WurdaDesign

public struct DescendantsDetailView: View {
    @Bindable var appState: AppState
    let entryID: String
    let lemma: String
    let gloss: String
    let attested: Bool

    public init(appState: AppState, entryID: String, lemma: String, gloss: String, attested: Bool) {
        self.appState = appState
        self.entryID = entryID
        self.lemma = lemma
        self.gloss = gloss
        self.attested = attested
    }

    public var body: some View {
        DescendantsPageView(
            appState: appState,
            entryID: entryID,
            lemma: lemma,
            gloss: gloss,
            attested: attested,
            maxWidth: UIDevice.current.userInterfaceIdiom == .pad ? 900 : 700
        )
        .background(WurdaColor.bgPage.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}

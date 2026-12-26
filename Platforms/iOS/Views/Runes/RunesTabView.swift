import SwiftUI
import UIKit
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct RunesTabView: View {
    public enum Mode: String, CaseIterable, Identifiable, Sendable {
        case write = "Write"
        case read = "Read"
        case name = "Name"

        public var id: String { rawValue }
    }

    @Bindable var appState: AppState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var mode: Mode = .write

    public init(appState: AppState) {
        self.appState = appState
    }

    private var isRegularPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad && horizontalSizeClass == .regular
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                    Text("Runes")
                        .font(WurdaTypography.title)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)

                    Picker("Runes mode", selection: $mode) {
                        ForEach(Mode.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    switch mode {
                    case .write:
                        RunesWriteView(appState: appState)
                    case .read:
                        RunesReadView(appState: appState)
                    case .name:
                        NameBuilderView(appState: appState)
                    }
                }
                .padding(.horizontal, WurdaSpace.s4)
                .padding(.top, WurdaSpace.s3)
                .padding(.bottom, WurdaSpace.s6)
                .frame(maxWidth: isRegularPad ? 920 : 700, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .scrollDismissesKeyboard(.immediately)
            .dismissKeyboardOnBackgroundTap()
            .toolbar(.hidden, for: .navigationBar)
            .onChange(of: mode) { _, _ in
                KeyboardDismissal.dismiss()
            }
            .onDisappear {
                KeyboardDismissal.dismiss()
            }
            .navigationDestination(for: WordRoute.self) { route in
                WordDetailView(appState: appState, entryIDOrLemma: route.idOrLemma)
            }
            .navigationDestination(for: InscriptionRoute.self) { route in
                InscriptionDetailView(appState: appState, idOrSignum: route.idOrSignum)
            }
            .navigationDestination(for: DescendantsRoute.self) { route in
                DescendantsDetailView(
                    appState: appState,
                    entryID: route.entryID,
                    lemma: route.lemma,
                    gloss: route.gloss,
                    attested: route.attested
                )
            }
        }
    }
}

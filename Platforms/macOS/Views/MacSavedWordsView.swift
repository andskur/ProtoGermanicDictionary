import SwiftUI
import WurdaDesign
import WurdaDesignUI

public struct MacSavedWordsView: View {
    @Bindable var appState: AppState
    @Bindable var macModel: MacAppModel

    @State private var statusMessage: String?
    @State private var statusIsError = false

    public init(appState: AppState, macModel: MacAppModel) {
        self.appState = appState
        self.macModel = macModel
    }

    private var entriesByID: [String: WordIndex.Entry] {
        Dictionary(uniqueKeysWithValues: (appState.wordIndex?.entries ?? []).map { ($0.id, $0) })
    }

    public var body: some View {
        HSplitView {
            listColumn
                .frame(minWidth: 280, idealWidth: 330, maxWidth: 420)
                .frame(maxHeight: .infinity)
                .background(WurdaColor.bgPage)

            detailPane
                .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
                .background(WurdaColor.bgPage)
        }
        .onAppear {
            macModel.activeToolbarTitle = "Saved words"
            if let first = appState.savedWords.first(where: { entriesByID[$0.entryId] != nil }) {
                macModel.savedHistory.seedIfEmpty(.word(first.entryId))
            }
        }
        .onChange(of: macModel.requestExportNonce) { _, _ in
            runExport()
        }
        .onChange(of: macModel.requestImportNonce) { _, _ in
            runImport()
        }
    }

    private var listColumn: some View {
        let lookup = entriesByID
        return ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                HStack(spacing: WurdaSpace.s2) {
                    Button("Export") {
                        runExport()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(WurdaColor.accent)

                    Button("Import") {
                        runImport()
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.horizontal, WurdaSpace.s2)

                if let statusMessage {
                    Text(statusMessage)
                        .font(WurdaTypography.small)
                        .foregroundStyle(statusIsError ? WurdaColor.accent : WurdaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, WurdaSpace.s2)
                        .wurdaSelectableText()
                }

                if appState.savedWords.isEmpty {
                    Text("No saved words yet. Open any word and press Save or \u{2318}S to keep it here.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .padding(.horizontal, WurdaSpace.s2)
                        .padding(.vertical, WurdaSpace.s2)
                } else {
                    VStack(spacing: 2) {
                        ForEach(appState.savedWords) { record in
                            if let entry = lookup[record.entryId] {
                                let isSelected = macModel.savedHistory.current == .word(entry.id)
                                HStack(spacing: WurdaSpace.s1) {
                                    Button {
                                        macModel.savedHistory.open(.word(entry.id))
                                    } label: {
                                        ResultRow(
                                            lemma: AppFormatting.displayLemma(entry.lemma, attested: entry.attested),
                                            gloss: entry.gloss,
                                            partOfSpeech: AppFormatting.humanClassLine(pos: entry.pos, gender: nil, wordClass: entry.wordClass),
                                            status: AppFormatting.attestationStatus(attested: entry.attested)
                                        )
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        appState.removeSaved(record.entryId)
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(WurdaColor.textMuted)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Remove saved word")
                                }
                                .padding(.horizontal, WurdaSpace.s2)
                                .background {
                                    if isSelected {
                                        RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                                            .fill(WurdaColor.bgHover)
                                    }
                                }
                            }
                        }
                    }

                    let validIDs = appState.savedWords.map(\.entryId).filter { lookup[$0] != nil }
                    if validIDs.count >= 2 {
                        Button("Compare these words") {
                            macModel.compareQueue = Array(validIDs.prefix(8))
                            macModel.selectSection(.compare)
                        }
                        .buttonStyle(.borderless)
                        .font(WurdaTypography.bodySemibold)
                        .foregroundStyle(WurdaColor.accent)
                        .padding(.horizontal, WurdaSpace.s2)
                    }
                }

                Text("Saved words stay on this device. There is no account.")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .padding(.horizontal, WurdaSpace.s2)
                    .padding(.top, WurdaSpace.s1)
            }
            .padding(WurdaSpace.s2)
        }
    }

    @ViewBuilder
    private var detailPane: some View {
        switch macModel.savedHistory.current {
        case .word(let id):
            WordPageView(
                appState: appState,
                entryIDOrLemma: id,
                allowTwoColumns: true,
                onOpenWord: { next in macModel.savedHistory.open(.word(next)) },
                onOpenInscription: { next in macModel.savedHistory.open(.inscription(next)) },
                onOpenDescendants: { desc in macModel.savedHistory.open(.descendants(desc)) },
                onLoadedDetail: { detail in macModel.updateLoadedWord(detail) }
            )
        case .inscription(let id):
            InscriptionPageView(
                appState: appState,
                idOrSignum: id,
                maxWidth: 920,
                onOpenWord: { next in macModel.savedHistory.open(.word(next)) },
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
            Text("Select a saved word to view its full entry.")
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.textSecondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func runExport() {
        if let outcome = MacSavedDataPanels.exportJSON(appState: appState) {
            statusMessage = outcome.message
            statusIsError = outcome.isError
        }
    }

    private func runImport() {
        if let outcome = MacSavedDataPanels.importJSON(appState: appState) {
            statusMessage = outcome.message
            statusIsError = outcome.isError
        }
    }
}

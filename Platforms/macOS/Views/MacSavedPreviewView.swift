import SwiftUI
import WurdaDesign
import WurdaDesignUI

public struct MacSavedPreviewView: View {
    @Bindable var appState: AppState
    @Bindable var macModel: MacAppModel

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
                .frame(minWidth: 270, idealWidth: 320, maxWidth: 420)
                .frame(maxHeight: .infinity)
                .background(WurdaColor.bgPage)

            detailPane
                .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
                .background(WurdaColor.bgPage)
        }
        .onAppear {
            if let first = appState.savedWords.first(where: { entriesByID[$0.entryId] != nil }) {
                macModel.savedHistory.seedIfEmpty(.word(first.entryId))
            }
        }
    }

    private var listColumn: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                Text("Saved words")
                    .font(WurdaTypography.heading)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .padding(.horizontal, WurdaSpace.s2)

                let lookup = entriesByID
                if appState.savedWords.isEmpty {
                    Text("No saved words yet. Open any word and press Save or \u{2318}S to keep it here.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .padding(.horizontal, WurdaSpace.s2)
                        .padding(.vertical, WurdaSpace.s2)
                } else {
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

                Text("Saved words stay on this device. There is no account.")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .padding(.horizontal, WurdaSpace.s2)
                    .padding(.top, WurdaSpace.s2)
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
}

public struct MacToolPlaceholderView: View {
    let title: String
    let subtitle: String

    public init(title: String, subtitle: String) {
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
            Text(title)
                .font(WurdaTypography.title)
                .foregroundStyle(WurdaColor.textPrimary)
            Text(subtitle)
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.textSecondary)
        }
        .padding(WurdaSpace.s6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(WurdaColor.bgPage)
    }
}

public struct MacComparePlaceholderView: View {
    @Bindable var appState: AppState
    @Bindable var macModel: MacAppModel

    public init(appState: AppState, macModel: MacAppModel) {
        self.appState = appState
        self.macModel = macModel
    }

    public var body: some View {
        let lookup = Dictionary(uniqueKeysWithValues: (appState.wordIndex?.entries ?? []).map { ($0.id, $0) })
        VStack(alignment: .leading, spacing: WurdaSpace.s3) {
            Text("Compare")
                .font(WurdaTypography.title)
                .foregroundStyle(WurdaColor.textPrimary)
            if macModel.compareQueue.isEmpty {
                Text("Select Compare on any word page to collect up to 8 words here.")
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textSecondary)
            } else {
                ForEach(macModel.compareQueue, id: \.self) { id in
                    if let entry = lookup[id] {
                        Text("\(AppFormatting.displayLemma(entry.lemma, attested: entry.attested)): \(entry.gloss)")
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textPrimary)
                    }
                }
            }
        }
        .padding(WurdaSpace.s6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(WurdaColor.bgPage)
    }
}

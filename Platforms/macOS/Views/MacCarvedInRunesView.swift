import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct MacCarvedInRunesView: View {
    @Bindable var appState: AppState
    @Bindable var macModel: MacAppModel
    let metadata: LoadedPackMetadata

    @State private var allInscriptions: [InscriptionSummary] = []
    @State private var query = ""
    @State private var isLoading = true
    @State private var loadError: String?
    @FocusState private var isSearchFocused: Bool

    public init(appState: AppState, macModel: MacAppModel, metadata: LoadedPackMetadata) {
        self.appState = appState
        self.macModel = macModel
        self.metadata = metadata
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var featuredWords: [WordIndex.Entry] {
        guard let index = appState.wordIndex else { return [] }
        let byID = Dictionary(uniqueKeysWithValues: index.entries.map { ($0.id, $0) })
        return FeaturedContent.carvedInRunes.compactMap { byID[$0.entryId] }
    }

    private var filteredInscriptions: [InscriptionSummary] {
        guard !trimmedQuery.isEmpty else { return allInscriptions }
        return allInscriptions.filter { item in
            if item.signum.lowercased().contains(trimmedQuery) { return true }
            if item.transliteration.lowercased().contains(trimmedQuery) { return true }
            if AppFormatting.cleanRundataText(item.transliteration).lowercased().contains(trimmedQuery) { return true }
            if let obj = item.objectTypeEn?.lowercased(), obj.contains(trimmedQuery) { return true }
            if let place = item.findPlace.place?.lowercased(), place.contains(trimmedQuery) { return true }
            if let parish = item.findPlace.parish?.lowercased(), parish.contains(trimmedQuery) { return true }
            if let district = item.findPlace.district?.lowercased(), district.contains(trimmedQuery) { return true }
            if let country = item.findPlace.country, AppFormatting.countryName(country).lowercased().contains(trimmedQuery) {
                return true
            }
            if let runes = item.runes, runes.contains(trimmedQuery) { return true }
            return false
        }
    }

    public var body: some View {
        HSplitView {
            leftListColumn
                .frame(minWidth: 280, idealWidth: 340, maxWidth: 420)
                .frame(maxHeight: .infinity)
                .background(WurdaColor.bgPage)

            detailPane
                .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
                .background(WurdaColor.bgPage)
        }
        .task {
            await loadInscriptions()
        }
        .onChange(of: macModel.focusSearchNonce) { _, _ in
            isSearchFocused = true
        }
    }

    private var leftListColumn: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                FocusableSearchField(
                    text: $query,
                    prompt: "Search inscriptions",
                    isFocused: $isSearchFocused,
                    shortcutHint: "\u{2318}F"
                )
                .accessibilityIdentifier("mac-carved-search-field")

                Text("\(AppFormatting.formatCount(filteredInscriptions.count)) of \(AppFormatting.formatCount(allInscriptions.isEmpty ? metadata.inscriptionCount : allInscriptions.count)) inscriptions")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
            }
            .padding(.horizontal, WurdaSpace.s3)
            .padding(.top, WurdaSpace.s3)
            .padding(.bottom, WurdaSpace.s2)
            .background(WurdaColor.bgPage)
            .overlay(alignment: .bottom) {
                Divider().overlay(WurdaColor.border)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: WurdaSpace.s1) {
                    if trimmedQuery.isEmpty && !featuredWords.isEmpty {
                        Text("Featured words")
                            .wurdaSectionHeadingStyle()
                            .padding(.horizontal, WurdaSpace.s2)
                            .padding(.top, WurdaSpace.s2)

                        ForEach(featuredWords) { entry in
                            let isSelected = macModel.carvedHistory.current == .word(entry.id)
                            Button {
                                macModel.carvedHistory.open(.word(entry.id))
                            } label: {
                                HStack(alignment: .center) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(WurdaTypography.lemmaDisplayString(AppFormatting.displayLemma(entry.lemma, attested: entry.attested)))
                                            .font(WurdaTypography.lemmaList)
                                            .foregroundStyle(WurdaColor.textPrimary)
                                        Text(entry.gloss)
                                            .font(WurdaTypography.small)
                                            .foregroundStyle(WurdaColor.textSecondary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: WurdaSpace.s2)
                                    LabelPill(AppFormatting.attestationStatus(attested: entry.attested))
                                }
                                .padding(.horizontal, WurdaSpace.s2)
                                .padding(.vertical, WurdaSpace.s2)
                                .background {
                                    if isSelected {
                                        RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                                            .fill(WurdaColor.bgHover)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }

                        Divider()
                            .overlay(WurdaColor.border)
                            .padding(.vertical, WurdaSpace.s2)

                        Text("Inscriptions")
                            .wurdaSectionHeadingStyle()
                            .padding(.horizontal, WurdaSpace.s2)
                    }

                    if isLoading {
                        ProgressView("Loading inscriptions...")
                            .padding(.vertical, WurdaSpace.s5)
                            .frame(maxWidth: .infinity)
                    } else if let loadError {
                        Text(loadError)
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.accent)
                            .padding(WurdaSpace.s2)
                    } else if filteredInscriptions.isEmpty {
                        Text("No inscriptions matched \u{201C}\(query.trimmingCharacters(in: .whitespacesAndNewlines))\u{201D}.")
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .padding(WurdaSpace.s2)
                    } else {
                        ForEach(filteredInscriptions, id: \.id) { item in
                            inscriptionRow(item)
                        }
                    }

                    Text(AppFormatting.rundataCredit)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                        .padding(.horizontal, WurdaSpace.s2)
                        .padding(.vertical, WurdaSpace.s3)
                }
                .padding(.horizontal, WurdaSpace.s2)
                .padding(.bottom, WurdaSpace.s4)
            }
        }
    }

    private func inscriptionRow(_ item: InscriptionSummary) -> some View {
        let title = item.findPlace.place.flatMap { place in
            if let obj = item.objectTypeEn {
                return "\(place) \(obj)"
            }
            return place
        } ?? item.objectTypeEn ?? item.signum
        let place = AppFormatting.formatSummaryFindPlace(signum: item.signum, findPlace: item.findPlace)
        let dating = AppFormatting.formatDatingEn(item.dating.text)
        let meta = [item.signum, place.isEmpty ? nil : place, dating.isEmpty ? nil : dating]
            .compactMap { $0 }
            .joined(separator: " \u{00B7} ")
        let isSelected = macModel.carvedHistory.current == .inscription(item.id)

        return Button {
            macModel.carvedHistory.open(.inscription(item.id))
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: WurdaSpace.s2) {
                    Text(title)
                        .font(WurdaTypography.bodySemibold)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: WurdaSpace.s1)
                    LabelPill(.attested)
                }

                if let runes = item.runes, !runes.isEmpty {
                    Text(runes)
                        .wurdaRunicFont(baseSize: 13, relativeTo: .body)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .lineLimit(1)
                } else if !item.transliteration.isEmpty {
                    Text(AppFormatting.cleanRundataText(item.transliteration))
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .lineLimit(1)
                }

                Text(meta)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, WurdaSpace.s2)
            .padding(.vertical, WurdaSpace.s2)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                        .fill(WurdaColor.bgHover)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var detailPane: some View {
        switch macModel.carvedHistory.current {
        case .inscription(let id):
            InscriptionPageView(
                appState: appState,
                idOrSignum: id,
                maxWidth: 920,
                onOpenWord: { next in
                    macModel.carvedHistory.open(.word(next))
                },
                onLoadedInscription: { title, runes in
                    macModel.updateLoadedInscription(title: title, runes: runes)
                }
            )
        case .word(let id):
            WordPageView(
                appState: appState,
                entryIDOrLemma: id,
                allowTwoColumns: true,
                onOpenWord: { next in
                    macModel.carvedHistory.open(.word(next))
                },
                onOpenInscription: { next in
                    macModel.carvedHistory.open(.inscription(next))
                },
                onOpenDescendants: { desc in
                    macModel.carvedHistory.open(.descendants(desc))
                },
                onLoadedDetail: { detail in
                    macModel.updateLoadedWord(detail)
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
            ProgressView("Loading inscriptions...")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func loadInscriptions() async {
        isLoading = true
        loadError = nil
        guard let engine = appState.engine else {
            loadError = "Dictionary engine is unavailable."
            isLoading = false
            return
        }
        do {
            let result = try await engine.inscriptions()
            allInscriptions = result.inscriptions
            if let preferred = result.inscriptions.first(where: { $0.signum == "DR 12" }) ?? result.inscriptions.first {
                macModel.carvedHistory.seedIfEmpty(.inscription(preferred.id))
            }
        } catch {
            loadError = "Could not load inscriptions."
        }
        isLoading = false
    }
}

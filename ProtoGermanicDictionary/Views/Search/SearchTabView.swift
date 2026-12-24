import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct SearchTabView: View {
    @Bindable var appState: AppState
    let metadata: LoadedPackMetadata

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var query = ""
    @State private var searchHits: [SearchHit] = []
    @State private var isSearching = false
    @State private var searchError: String?
    @State private var searchTask: Task<Void, Never>?

    @State private var wotdDetail: EntryDetail?
    @State private var wotdInscriptionLine: String?
    @State private var carvedEntries: [(id: String, lemma: String, gloss: String)] = []
    @State private var didLoadFeatured = false

    public init(appState: AppState, metadata: LoadedPackMetadata) {
        self.appState = appState
        self.metadata = metadata
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var primaryHits: [SearchHit] {
        searchHits.filter { $0.matched.kind != .headwordTypo }
    }

    private var typoHits: [SearchHit] {
        searchHits.filter { $0.matched.kind == .headwordTypo }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                    Text("Search")
                        .font(WurdaTypography.title)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)

                    SearchField(
                        text: $query,
                        prompt: "English, a word or one of its forms",
                        onSubmit: { triggerSearch() }
                    )

                    if trimmedQuery.isEmpty {
                        emptyStateContent
                    } else {
                        resultsContent
                    }
                }
                .padding(.horizontal, WurdaSpace.s4)
                .padding(.top, WurdaSpace.s3)
                .padding(.bottom, WurdaSpace.s6)
                .frame(maxWidth: 700, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: WordRoute.self) { route in
                WordDetailView(appState: appState, entryIDOrLemma: route.idOrLemma)
            }
            .navigationDestination(for: InscriptionRoute.self) { route in
                InscriptionDetailView(appState: appState, idOrSignum: route.idOrSignum)
            }
            .navigationDestination(for: DescendantsRoute.self) { route in
                DescendantsDetailView(appState: appState, entryID: route.entryID, lemma: route.lemma, gloss: route.gloss, attested: route.attested)
            }
            .navigationDestination(for: BrowseWordsRoute.self) { _ in
                BrowseWordsView(appState: appState, metadata: metadata)
            }
            .task {
                await loadFeaturedIfNeeded()
            }
            .onChange(of: query) { _, _ in
                triggerSearch()
            }
        }
    }

    @ViewBuilder
    private var emptyStateContent: some View {
        if let wotd = wotdDetail {
            NavigationLink(value: WordRoute(idOrLemma: wotd.id)) {
                wordOfTheDayCard(wotd)
            }
            .buttonStyle(.plain)
        } else if let wotdIndex = appState.wordIndex.flatMap({ FeaturedContent.pickWordOfTheDay(from: $0) }) {
            NavigationLink(value: WordRoute(idOrLemma: wotdIndex.id)) {
                SectionCard(title: "Word of the day") {
                    HStack(alignment: .firstTextBaseline) {
                        Text(WurdaTypography.lemmaDisplayString(AppFormatting.displayLemma(wotdIndex.lemma, attested: wotdIndex.attested)))
                            .font(WurdaTypography.lemmaList)
                            .foregroundStyle(WurdaColor.textPrimary)
                        Spacer()
                        LabelPill(AppFormatting.attestationStatus(attested: wotdIndex.attested))
                    }
                    Text(wotdIndex.gloss)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                }
            }
            .buttonStyle(.plain)
        }

        if !carvedEntries.isEmpty {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                Text("Carved in runes")
                    .wurdaSectionHeadingStyle()
                    .accessibilityAddTraits(.isHeader)

                VStack(spacing: 0) {
                    ForEach(Array(carvedEntries.enumerated()), id: \.element.id) { idx, item in
                        NavigationLink(value: WordRoute(idOrLemma: item.id)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(WurdaTypography.lemmaDisplayString(item.lemma))
                                    .font(WurdaTypography.lemmaList)
                                    .foregroundStyle(WurdaColor.textPrimary)
                                Text(item.gloss)
                                    .font(WurdaTypography.body)
                                    .foregroundStyle(WurdaColor.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                            .padding(.vertical, WurdaSpace.s2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if idx < carvedEntries.count - 1 {
                            Divider().overlay(WurdaColor.border)
                        }
                    }
                }
            }
        }

        NavigationLink(value: BrowseWordsRoute()) {
            HStack {
                Text("Browse all \(AppFormatting.formatCount(metadata.entryCount)) words")
                    .font(WurdaTypography.bodySemibold)
                    .foregroundStyle(WurdaColor.textPrimary)
                Spacer()
                Text("A-Z")
                    .font(WurdaTypography.bodySemibold)
                    .foregroundStyle(WurdaColor.accent)
            }
            .padding(.horizontal, WurdaSpace.s5)
            .padding(.vertical, WurdaSpace.s3)
            .frame(maxWidth: .infinity, minHeight: WurdaLayout.minTouchTarget)
            .background(
                RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                    .fill(WurdaColor.bgCard)
            )
            .overlay(
                RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                    .stroke(WurdaColor.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func wordOfTheDayCard(_ detail: EntryDetail) -> some View {
        let firstGloss = detail.senses.first?.glosses.first?.text ?? ""
        return SectionCard(title: "Word of the day") {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                    LabelPill(AppFormatting.attestationStatus(for: detail.label))
                    Text(WurdaTypography.lemmaDisplayString(AppFormatting.displayLemma(detail.lemma, label: detail.label)))
                        .font(WurdaTypography.headwordCompact)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: WurdaSpace.s2) {
                    Text(WurdaTypography.lemmaDisplayString(AppFormatting.displayLemma(detail.lemma, label: detail.label)))
                        .font(WurdaTypography.headwordCompact)
                        .foregroundStyle(WurdaColor.textPrimary)
                    Spacer(minLength: WurdaSpace.s2)
                    LabelPill(AppFormatting.attestationStatus(for: detail.label))
                }
            }

            if !firstGloss.isEmpty {
                Text(firstGloss)
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textPrimary)
            }

            if let runes = detail.runes, !runes.text.isEmpty {
                Text(runes.text)
                    .wurdaRunicFont(baseSize: WurdaFontMetrics.headingSize, relativeTo: .title3)
                    .foregroundStyle(WurdaColor.textPrimary)
            }

            if let line = wotdInscriptionLine, !line.isEmpty {
                Text(line)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var resultsContent: some View {
        if isSearching && searchHits.isEmpty {
            HStack(spacing: WurdaSpace.s2) {
                ProgressView()
                Text("Searching...")
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textSecondary)
            }
            .padding(.vertical, WurdaSpace.s4)
        } else if let searchError {
            Text(searchError)
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.accent)
        } else if searchHits.isEmpty {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                Text("No words matched \u{201C}\(trimmedQuery)\u{201D}.")
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textPrimary)
                Text("Try an English meaning, a Proto-Germanic word, or an inflected form.")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
            }
            .padding(.vertical, WurdaSpace.s4)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(primaryHits.enumerated()), id: \.element.entryId) { idx, hit in
                    resultLink(hit)
                    if idx < primaryHits.count - 1 {
                        Divider().overlay(WurdaColor.border)
                    }
                }
            }

            if !typoHits.isEmpty {
                VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                    Text("Also spelled like \u{201C}\(trimmedQuery)\u{201D}")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .padding(.top, WurdaSpace.s2)

                    VStack(spacing: 0) {
                        ForEach(Array(typoHits.enumerated()), id: \.element.entryId) { idx, hit in
                            resultLink(hit)
                            if idx < typoHits.count - 1 {
                                Divider().overlay(WurdaColor.border)
                            }
                        }
                    }
                }
            }
        }
    }

    private func resultLink(_ hit: SearchHit) -> some View {
        NavigationLink(value: WordRoute(idOrLemma: hit.entryId)) {
            ResultRow(
                lemma: AppFormatting.displayLemma(hit.lemma, label: hit.label),
                gloss: hit.glossPreview,
                partOfSpeech: AppFormatting.humanClassLine(pos: hit.pos, gender: hit.gender, wordClass: hit.class),
                status: AppFormatting.attestationStatus(for: hit.label)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func triggerSearch() {
        searchTask?.cancel()
        let currentQuery = trimmedQuery
        guard !currentQuery.isEmpty else {
            searchHits = []
            searchError = nil
            isSearching = false
            return
        }
        guard let engine = appState.engine else { return }

        isSearching = true
        searchError = nil
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            do {
                let res = try await engine.search(SearchRequest(
                    query: currentQuery,
                    language: "gem-pro",
                    mode: .auto,
                    limit: 40,
                    typos: true,
                    attestedOnly: false
                ))
                guard !Task.isCancelled else { return }
                searchHits = res.hits
                isSearching = false
            } catch {
                guard !Task.isCancelled else { return }
                searchError = "Could not search right now."
                isSearching = false
            }
        }
    }

    private func loadFeaturedIfNeeded() async {
        guard !didLoadFeatured else { return }
        didLoadFeatured = true
        guard let engine = appState.engine, let index = appState.wordIndex else { return }

        if let wotd = FeaturedContent.pickWordOfTheDay(from: index) {
            if let result = try? await engine.entry(EntryRequest(idOrLemma: wotd.id, language: "gem-pro", withRunes: true)),
               case .found(let detail) = result {
                wotdDetail = detail
                if let att = detail.attestations?.first {
                    let objectLabel = att.objectTypeEn ?? "inscription"
                    let place = AppFormatting.formatCompactAttestationPlace(signum: att.signum, rawFindPlace: att.findPlace)
                    let dating = AppFormatting.formatDatingEn(att.dating)
                    var parts = ["Carved on \(objectLabel) (\(att.signum))"]
                    if let place, !place.isEmpty { parts.append(place) }
                    if !dating.isEmpty { parts.append(dating) }
                    wotdInscriptionLine = parts.joined(separator: ", ")
                }
            }
        }

        let byID = Dictionary(uniqueKeysWithValues: index.entries.map { ($0.id, $0) })
        let items = FeaturedContent.carvedInRunes
            .filter { $0.entryId != wotdDetail?.id }
            .prefix(3)
            .compactMap { item -> (id: String, lemma: String, gloss: String)? in
                guard let entry = byID[item.entryId] else { return nil }
                return (
                    id: entry.id,
                    lemma: AppFormatting.displayLemma(entry.lemma, attested: entry.attested),
                    gloss: entry.gloss
                )
            }
        carvedEntries = items
    }
}

public struct WordRoute: Hashable, Sendable {
    public let idOrLemma: String
    public init(idOrLemma: String) {
        self.idOrLemma = idOrLemma
    }
}

public struct InscriptionRoute: Hashable, Sendable {
    public let idOrSignum: String
    public init(idOrSignum: String) {
        self.idOrSignum = idOrSignum
    }
}

public struct DescendantsRoute: Hashable, Sendable {
    public let entryID: String
    public let lemma: String
    public let gloss: String
    public let attested: Bool
    public init(entryID: String, lemma: String, gloss: String, attested: Bool) {
        self.entryID = entryID
        self.lemma = lemma
        self.gloss = gloss
        self.attested = attested
    }
}

public struct BrowseWordsRoute: Hashable, Sendable {
    public init() {}
}

import SwiftUI
import UIKit
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct WordsTabView: View {
    @Bindable var appState: AppState
    let metadata: LoadedPackMetadata

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var navigationPath = NavigationPath()
    @State private var query = ""
    @State private var searchHits: [SearchHit] = []
    @State private var isSearching = false
    @State private var searchError: String?
    @State private var searchTask: Task<Void, Never>?

    @State private var selectedFilter: WordIndexBrowsing.KindFilter = .all
    @State private var cachedSections: [WordIndexBrowsing.LetterSection] = []
    @State private var activeLetter: String = "a"
    @State private var jumpRequest: WordsJumpRequest?
    @State private var jumpNonce = 0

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

    private var filteredCount: Int {
        cachedSections.reduce(0) { $0 + $1.entries.count }
    }

    public var body: some View {
        NavigationStack(path: $navigationPath) {
            VStack(spacing: 0) {
                pinnedHeader

                if trimmedQuery.isEmpty {
                    browseContent
                } else {
                    searchResultsContent
                }
            }
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .dismissKeyboardOnBackgroundTap()
            .toolbar(.hidden, for: .navigationBar)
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
            .onAppear {
                rebuildSectionsIfNeeded(force: cachedSections.isEmpty)
            }
            .onDisappear {
                KeyboardDismissal.dismiss()
            }
            .onChange(of: selectedFilter) { _, _ in
                KeyboardDismissal.dismiss()
                rebuildSectionsIfNeeded(force: true)
            }
            .onChange(of: appState.wordIndex?.count) { _, _ in
                rebuildSectionsIfNeeded(force: true)
            }
            .onChange(of: query) { _, _ in
                triggerSearch()
            }
        }
    }

    private var pinnedHeader: some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s3) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                    wordsTitle
                    if trimmedQuery.isEmpty {
                        kindFilterMenu
                    }
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: WurdaSpace.s3) {
                    wordsTitle
                    Spacer(minLength: WurdaSpace.s2)
                    if trimmedQuery.isEmpty {
                        kindFilterMenu
                    }
                }
            }

            SearchField(
                text: $query,
                prompt: "English, a word or one of its forms",
                onSubmit: {
                    KeyboardDismissal.dismiss()
                    triggerSearch(immediate: true)
                }
            )
            .submitLabel(.search)
            .accessibilityIdentifier("words-search-field")

            if trimmedQuery.isEmpty && selectedFilter != .all {
                Text("\(AppFormatting.formatCount(filteredCount)) \(selectedFilter.rawValue.lowercased())")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
            }
        }
        .padding(.horizontal, WurdaSpace.s4)
        .padding(.top, WurdaSpace.s3)
        .padding(.bottom, WurdaSpace.s3)
        .frame(maxWidth: 700, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .center)
        .background(WurdaColor.bgPage)
        .overlay(alignment: .bottom) {
            Divider().overlay(WurdaColor.border)
        }
    }

    private var wordsTitle: some View {
        Text("Words")
            .font(WurdaTypography.title)
            .foregroundStyle(WurdaColor.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    private var kindFilterMenu: some View {
        Menu {
            Picker("Filter by kind", selection: $selectedFilter) {
                ForEach(WordIndexBrowsing.KindFilter.allCases) { filter in
                    Text(filter.rawValue).tag(filter)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(selectedFilter.rawValue)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
            }
            .font(WurdaTypography.bodySemibold)
            .foregroundStyle(WurdaColor.accent)
            .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .trailing)
        }
        .accessibilityLabel("Filter by kind: \(selectedFilter.rawValue)")
        .accessibilityIdentifier("words-kind-filter")
    }

    private var browseContent: some View {
        HStack(spacing: 0) {
            WordsTableView(
                sections: cachedSections,
                filterKey: selectedFilter.rawValue,
                jumpRequest: jumpRequest,
                onVisibleLetterChange: { letter in
                    if activeLetter != letter {
                        activeLetter = letter
                    }
                },
                onSelectEntry: { entry in
                    KeyboardDismissal.dismiss()
                    navigationPath.append(WordRoute(idOrLemma: entry.id))
                }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if cachedSections.count > 1 {
                AlphabetRailView(
                    sections: cachedSections,
                    activeLetter: activeLetter,
                    onJump: { letter in
                        KeyboardDismissal.dismiss()
                        jumpTo(letter)
                    }
                )
                .frame(width: 30)
                .frame(maxHeight: .infinity)
                .background(WurdaColor.bgPage)
            }
        }
        .frame(maxWidth: 730, alignment: .center)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private var searchResultsContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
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
                        Text("Try an English meaning, a \(AppConfig.current.languageName) word, or an inflected form.")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                    }
                    .padding(.vertical, WurdaSpace.s4)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(primaryHits.enumerated()), id: \.element.entryId) { idx, hit in
                            resultButton(hit)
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
                                    resultButton(hit)
                                    if idx < typoHits.count - 1 {
                                        Divider().overlay(WurdaColor.border)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, WurdaSpace.s4)
            .padding(.top, WurdaSpace.s3)
            .padding(.bottom, WurdaSpace.s6)
            .frame(maxWidth: 700, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private func resultButton(_ hit: SearchHit) -> some View {
        Button {
            KeyboardDismissal.dismiss()
            navigationPath.append(WordRoute(idOrLemma: hit.entryId))
        } label: {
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

    private func rebuildSectionsIfNeeded(force: Bool) {
        guard force else { return }
        let entries = appState.wordIndex?.entries ?? []
        let rebuilt = WordIndexBrowsing.sections(from: entries, filter: selectedFilter)
        cachedSections = rebuilt
        if let first = rebuilt.first?.letter {
            activeLetter = first
        }
    }

    private func jumpTo(_ letter: String) {
        jumpNonce += 1
        activeLetter = letter
        jumpRequest = WordsJumpRequest(letter: letter, nonce: jumpNonce)
    }

    private func triggerSearch(immediate: Bool = false) {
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
            if !immediate {
                try? await Task.sleep(for: .milliseconds(120))
            }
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
}

// MARK: - Side Alphabet Rail (tap & continuous drag)

private struct AlphabetRailView: View {
    let sections: [WordIndexBrowsing.LetterSection]
    let activeLetter: String
    let onJump: (String) -> Void

    @State private var lastDraggedLetter: String?

    var body: some View {
        GeometryReader { geo in
            let count = max(1, sections.count)
            let verticalPadding: CGFloat = 6
            let availableHeight = max(1, geo.size.height - verticalPadding * 2)
            let rowHeight = min(26, availableHeight / CGFloat(count))
            let totalRailHeight = rowHeight * CGFloat(count)
            let topOffset = max(verticalPadding, (geo.size.height - totalRailHeight) / 2)
            let fontSize = min(12, max(9.5, rowHeight * 0.62))
            let pillSize = min(20, max(14, rowHeight - 2))

            VStack(spacing: 0) {
                ForEach(sections) { section in
                    let isSelected = activeLetter == section.letter
                    Button {
                        onJump(section.letter)
                    } label: {
                        Text(section.displayTitle)
                            .font(.custom(WurdaFonts.interSemiBold.postScriptName, size: fontSize))
                            .foregroundStyle(isSelected ? WurdaColor.onAccent : WurdaColor.accent)
                            .frame(width: pillSize, height: pillSize)
                            .background {
                                if isSelected {
                                    Circle().fill(WurdaColor.accent)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: rowHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("alphabet-\(section.letter)")
                    .accessibilityLabel("Jump to letter \(section.displayTitle)")
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
            .padding(.top, topOffset)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("words-alphabet-rail")
            .highPriorityGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        let localY = value.location.y - topOffset
                        let rawIndex = Int(floor(localY / rowHeight))
                        let clamped = min(max(0, rawIndex), sections.count - 1)
                        let letter = sections[clamped].letter
                        if lastDraggedLetter != letter {
                            lastDraggedLetter = letter
                            if UIAccessibility.isVoiceOverRunning == false {
                                let generator = UISelectionFeedbackGenerator()
                                generator.selectionChanged()
                            }
                            onJump(letter)
                        }
                    }
                    .onEnded { _ in
                        lastDraggedLetter = nil
                    }
            )
        }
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

import SwiftUI
import UIKit
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct WordsTabView: View {
    @Bindable var appState: AppState
    let metadata: LoadedPackMetadata

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var splitBridge = WordsSplitBridge()
    @State private var scrollStore = WordsScrollStore()

    @State private var query = ""
    @State private var searchHits: [SearchHit] = []
    @State private var isSearching = false
    @State private var searchError: String?
    @State private var searchTask: Task<Void, Never>?
    @FocusState private var isSearchFocused: Bool

    @State private var selectedFilter: WordIndexBrowsing.KindFilter = .all
    @State private var cachedSections: [WordIndexBrowsing.LetterSection] = []
    @State private var activeLetter: String = "a"
    @State private var jumpRequest: WordsJumpRequest?
    @State private var jumpNonce = 0
    @State private var keyboardFocusedEntryID: String?
    @State private var revealRequest: WordsRevealRequest?
    @State private var revealNonce = 0

    public init(appState: AppState, metadata: LoadedPackMetadata) {
        self.appState = appState
        self.metadata = metadata
    }

    private var isPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    private var isRegularPad: Bool {
        isPad && horizontalSizeClass == .regular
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

    private var defaultWordOfTheDayID: String? {
        guard let index = appState.wordIndex else { return nil }
        return FeaturedContent.pickWordOfTheDay(from: index)?.id ?? index.entries.first?.id
    }

    private var activeRightPaneWordID: String? {
        splitBridge.selectedWordID ?? defaultWordOfTheDayID
    }

    private var orderedVisibleEntryIDs: [String] {
        if !trimmedQuery.isEmpty {
            return (primaryHits + typoHits).map(\.entryId)
        }
        return cachedSections.flatMap { $0.entries.map(\.id) }
    }

    public var body: some View {
        Group {
            if isRegularPad {
                regularSplitBody
            } else {
                compactStackBody
            }
        }
        .background {
            if WordsKeyboardNavigator.areListShortcutsEnabled(
                isRegularPad: isRegularPad,
                detailPathIsEmpty: splitBridge.detailPath.isEmpty
            ) {
                padKeyboardShortcuts
            }
        }
        .onAppear {
            rebuildSectionsIfNeeded(force: cachedSections.isEmpty)
        }
        .onDisappear {
            KeyboardDismissal.dismiss()
        }
        .onChange(of: selectedFilter) { _, _ in
            KeyboardDismissal.dismiss()
            scrollStore.anchor = nil
            rebuildSectionsIfNeeded(force: true)
        }
        .onChange(of: appState.wordIndex?.count) { _, _ in
            rebuildSectionsIfNeeded(force: true)
        }
        .onChange(of: query) { _, _ in
            keyboardFocusedEntryID = nil
            triggerSearch()
        }
        .onChange(of: isRegularPad) { wasRegular, nowRegular in
            guard wasRegular != nowRegular else { return }
            if nowRegular {
                splitBridge.transitionToRegular()
                columnVisibility = .all
            } else {
                splitBridge.transitionToCompact(defaultWordID: defaultWordOfTheDayID)
            }
        }
    }

    private var regularSplitBody: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            VStack(spacing: 0) {
                pinnedHeader(fullWidth: true)

                if trimmedQuery.isEmpty {
                    browseContent(isRegularSplit: true)
                } else {
                    searchResultsContent(isRegularSplit: true)
                }
            }
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .dismissKeyboardOnBackgroundTap()
            .toolbar(removing: .sidebarToggle)
            .toolbar(.hidden, for: .navigationBar)
            .navigationSplitViewColumnWidth(min: 320, ideal: 350, max: 390)
        } detail: {
            NavigationStack(path: $splitBridge.detailPath) {
                Group {
                    if let wordID = activeRightPaneWordID {
                        WordDetailView(
                            appState: appState,
                            entryIDOrLemma: wordID,
                            isSplitDetailRoot: true,
                            onOpenWord: { id in
                                splitBridge.detailPath.append(.word(id))
                            },
                            onOpenInscription: { id in
                                splitBridge.detailPath.append(.inscription(id))
                            },
                            onOpenDescendants: { route in
                                splitBridge.detailPath.append(.descendants(route))
                            }
                        )
                    } else {
                        ProgressView("Opening dictionary...")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(WurdaColor.bgPage.ignoresSafeArea())
                            .toolbar(.hidden, for: .navigationBar)
                    }
                }
                .navigationDestination(for: DetailPushRoute.self) { route in
                    destinationView(for: route, inDetailStack: true)
                }
            }
            .background(WurdaColor.bgPage.ignoresSafeArea())
        }
        .navigationSplitViewStyle(.balanced)
        .background(WurdaColor.bgPage.ignoresSafeArea())
        .background(PadContainerBackground())
    }

    private var compactStackBody: some View {
        NavigationStack(path: $splitBridge.compactPath) {
            VStack(spacing: 0) {
                pinnedHeader(fullWidth: false)

                if trimmedQuery.isEmpty {
                    browseContent(isRegularSplit: false)
                } else {
                    searchResultsContent(isRegularSplit: false)
                }
            }
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .dismissKeyboardOnBackgroundTap()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: DetailPushRoute.self) { route in
                destinationView(for: route, inDetailStack: false)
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

    @ViewBuilder
    private func destinationView(for route: DetailPushRoute, inDetailStack: Bool) -> some View {
        switch route {
        case .word(let id):
            WordDetailView(
                appState: appState,
                entryIDOrLemma: id,
                onOpenWord: { nextID in
                    appendRoute(.word(nextID), inDetailStack: inDetailStack)
                },
                onOpenInscription: { nextID in
                    appendRoute(.inscription(nextID), inDetailStack: inDetailStack)
                },
                onOpenDescendants: { desc in
                    appendRoute(.descendants(desc), inDetailStack: inDetailStack)
                }
            )
        case .inscription(let id):
            InscriptionDetailView(
                appState: appState,
                idOrSignum: id,
                onOpenWord: { nextID in
                    appendRoute(.word(nextID), inDetailStack: inDetailStack)
                }
            )
        case .descendants(let desc):
            DescendantsDetailView(
                appState: appState,
                entryID: desc.entryID,
                lemma: desc.lemma,
                gloss: desc.gloss,
                attested: desc.attested
            )
        }
    }

    private func appendRoute(_ route: DetailPushRoute, inDetailStack: Bool) {
        if inDetailStack {
            splitBridge.detailPath.append(route)
        } else {
            splitBridge.compactPath.append(route)
        }
    }

    private var padKeyboardShortcuts: some View {
        ZStack {
            Button("") {
                isSearchFocused = true
            }
            .keyboardShortcut("f", modifiers: .command)

            Button("") {
                moveKeyboardSelection(delta: 1)
            }
            .keyboardShortcut(.downArrow, modifiers: [])

            Button("") {
                moveKeyboardSelection(delta: -1)
            }
            .keyboardShortcut(.upArrow, modifiers: [])

            if !isSearchFocused, let focused = keyboardFocusedEntryID {
                Button("") {
                    openWord(id: focused)
                }
                .keyboardShortcut(.return, modifiers: [])
            }
        }
        .opacity(0.001)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func pinnedHeader(fullWidth: Bool) -> some View {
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

            if isPad {
                FocusableSearchField(
                    text: $query,
                    prompt: "English, a word or one of its forms",
                    isFocused: $isSearchFocused,
                    onSubmit: {
                        KeyboardDismissal.dismiss()
                        triggerSearch(immediate: true)
                    }
                )
                .submitLabel(.search)
                .accessibilityIdentifier("words-search-field")
            } else {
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
            }

            if trimmedQuery.isEmpty && selectedFilter != .all {
                Text("\(AppFormatting.formatCount(filteredCount)) \(selectedFilter.rawValue.lowercased())")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
            }
        }
        .padding(.horizontal, WurdaSpace.s4)
        .padding(.top, WurdaSpace.s3)
        .padding(.bottom, WurdaSpace.s3)
        .frame(maxWidth: fullWidth ? .infinity : 700, alignment: .leading)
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
        .wurdaPointerHover()
        .accessibilityLabel("Filter by kind: \(selectedFilter.rawValue)")
        .accessibilityIdentifier("words-kind-filter")
    }

    private func browseContent(isRegularSplit: Bool) -> some View {
        HStack(spacing: 0) {
            WordsTableView(
                sections: cachedSections,
                filterKey: selectedFilter.rawValue,
                jumpRequest: jumpRequest,
                selectedEntryID: isRegularSplit ? activeRightPaneWordID : nil,
                keyboardFocusedEntryID: isRegularSplit ? keyboardFocusedEntryID : nil,
                showsSelectionHighlight: isRegularSplit,
                scrollStore: isPad ? scrollStore : nil,
                revealEntryRequest: revealRequest,
                onVisibleLetterChange: { letter in
                    if activeLetter != letter {
                        activeLetter = letter
                    }
                },
                onSelectEntry: { entry in
                    KeyboardDismissal.dismiss()
                    openWord(id: entry.id)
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
        .frame(maxWidth: isRegularSplit ? .infinity : 700, alignment: .center)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private func searchResultsContent(isRegularSplit: Bool) -> some View {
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
                            resultButton(hit, isRegularSplit: isRegularSplit)
                            if idx < primaryHits.count - 1 && !isRegularSplit {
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
                                    resultButton(hit, isRegularSplit: isRegularSplit)
                                    if idx < typoHits.count - 1 && !isRegularSplit {
                                        Divider().overlay(WurdaColor.border)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, isRegularSplit ? WurdaSpace.s2 : WurdaSpace.s4)
            .padding(.top, WurdaSpace.s3)
            .padding(.bottom, WurdaSpace.s6)
            .frame(maxWidth: isRegularSplit ? .infinity : 700, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private func resultButton(_ hit: SearchHit, isRegularSplit: Bool) -> some View {
        let isSelected = isRegularSplit && activeRightPaneWordID == hit.entryId
        let isFocused = isRegularSplit && keyboardFocusedEntryID == hit.entryId && !isSelected

        return Button {
            KeyboardDismissal.dismiss()
            openWord(id: hit.entryId)
        } label: {
            ResultRow(
                lemma: AppFormatting.displayLemma(hit.lemma, label: hit.label),
                gloss: hit.glossPreview,
                partOfSpeech: AppFormatting.humanClassLine(pos: hit.pos, gender: hit.gender, wordClass: hit.class),
                status: AppFormatting.attestationStatus(for: hit.label)
            )
            .padding(.horizontal, isRegularSplit ? WurdaSpace.s2 : 0)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                        .fill(WurdaColor.bgHover)
                }
            }
            .overlay {
                if isFocused {
                    RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                        .stroke(WurdaColor.focus, lineWidth: 1.5)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .wurdaPointerHover()
    }

    private func openWord(id: String) {
        if isRegularPad {
            keyboardFocusedEntryID = id
            splitBridge.selectedWordID = id
            splitBridge.detailPath = []
        } else {
            keyboardFocusedEntryID = nil
            splitBridge.compactPath.append(.word(id))
        }
    }

    private func moveKeyboardSelection(delta: Int) {
        let ordered = orderedVisibleEntryIDs
        let anchor = keyboardFocusedEntryID ?? (isRegularPad ? activeRightPaneWordID : nil)
        guard let nextID = WordsKeyboardNavigator.nextID(current: anchor, in: ordered, delta: delta) else {
            return
        }
        isSearchFocused = false
        keyboardFocusedEntryID = nextID
        if trimmedQuery.isEmpty {
            revealNonce += 1
            revealRequest = WordsRevealRequest(entryID: nextID, nonce: revealNonce)
        }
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
                    language: AppConfig.current.languageCode,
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
                    .wurdaPointerHover()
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

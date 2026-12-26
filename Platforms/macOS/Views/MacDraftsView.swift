import SwiftUI
import UniformTypeIdentifiers
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct MacDraftsView: View {
    @Bindable var appState: AppState
    @Bindable var macModel: MacAppModel

    public init(appState: AppState, macModel: MacAppModel) {
        self.appState = appState
        self.macModel = macModel
    }

    public var body: some View {
        HSplitView {
            listColumn
                .frame(minWidth: 260, idealWidth: 300, maxWidth: 380)
                .frame(maxHeight: .infinity)
                .background(WurdaColor.bgPage)

            editorPane
                .frame(minWidth: 440, maxWidth: .infinity, maxHeight: .infinity)
                .background(WurdaColor.bgPage)
        }
        .onAppear {
            macModel.activeToolbarTitle = "Drafts"
            if macModel.selectedDraftID == nil, let first = appState.drafts.first {
                macModel.selectedDraftID = first.id
            }
        }
    }

    private var listColumn: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                Button("New draft") {
                    let created = appState.createDraft(name: "Untitled draft")
                    macModel.selectedDraftID = created.id
                }
                .buttonStyle(.borderedProminent)
                .tint(WurdaColor.accent)
                .padding(.horizontal, WurdaSpace.s2)

                if appState.drafts.isEmpty {
                    Text("No drafts yet. Build a runic inscription from dictionary words or your own words.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .padding(.horizontal, WurdaSpace.s2)
                } else {
                    VStack(spacing: 2) {
                        ForEach(appState.drafts) { draft in
                            let isSelected = macModel.selectedDraftID == draft.id
                            HStack(spacing: WurdaSpace.s1) {
                                Button {
                                    macModel.selectedDraftID = draft.id
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(draft.name.isEmpty ? "Untitled draft" : draft.name)
                                            .font(WurdaTypography.lemmaList)
                                            .foregroundStyle(WurdaColor.textPrimary)
                                            .lineLimit(1)
                                        let preview = DraftHelpers.transliteration(for: draft.items)
                                        Text(preview.isEmpty ? "Empty draft" : preview)
                                            .font(WurdaTypography.small)
                                            .foregroundStyle(WurdaColor.textSecondary)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, WurdaSpace.s2)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                Button {
                                    let removingSelected = (macModel.selectedDraftID == draft.id)
                                    appState.removeDraft(draft.id)
                                    if removingSelected {
                                        macModel.selectedDraftID = appState.drafts.first?.id
                                    }
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(WurdaColor.textMuted)
                                }
                                .buttonStyle(.plain)
                                .help("Delete draft")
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
            }
            .padding(WurdaSpace.s2)
        }
    }

    @ViewBuilder
    private var editorPane: some View {
        if let id = macModel.selectedDraftID,
           appState.drafts.contains(where: { $0.id == id }) {
            MacDraftEditorView(appState: appState, macModel: macModel, draftID: id)
        } else {
            Text("Create or select a draft to edit runes and reorder words by dragging.")
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.textSecondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct MacDraftEditorView: View {
    @Bindable var appState: AppState
    @Bindable var macModel: MacAppModel
    let draftID: String

    @State private var draft: DraftRecord?
    @State private var renderedRunes = ""
    @State private var runeCount = 0
    @State private var sharedInscriptions: [DraftHelpers.SharedInscriptionMatch] = []
    @State private var staveGroups: [DraftHelpers.StaveGroup] = []
    @State private var showAddSheet = false
    @State private var addQuery = ""
    @State private var freeText = ""
    @State private var draggingItemID: String?
    @State private var recomputeTask: Task<Void, Never>?
    @FocusState private var isAddSearchFocused: Bool

    private var entriesByID: [String: WordIndex.Entry] {
        Dictionary(uniqueKeysWithValues: (appState.wordIndex?.entries ?? []).map { ($0.id, $0) })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                if let current = draft {
                    TextField(
                        "Draft title",
                        text: Binding(
                            get: { current.name },
                            set: { newValue in
                                draft?.name = newValue
                                if let d = draft { appState.updateDraft(d) }
                            }
                        )
                    )
                    .textFieldStyle(.plain)
                    .font(WurdaTypography.title)
                    .foregroundStyle(WurdaColor.textPrimary)

                    RunePanel(
                        runes: renderedRunes.isEmpty ? "\u{2013}" : renderedRunes,
                        transliteration: DraftHelpers.transliteration(for: current.items),
                        scriptName: "\(runeCount) \(runeCount == 1 ? "rune" : "runes")",
                        status: .reconstructed
                    )

                    SectionCard {
                        if current.items.isEmpty {
                            Text("Add dictionary words or your own words below.")
                                .font(WurdaTypography.body)
                                .foregroundStyle(WurdaColor.textSecondary)
                        } else {
                            let lookup = entriesByID
                            VStack(spacing: 0) {
                                ForEach(Array(current.items.enumerated()), id: \.element.id) { idx, item in
                                    itemRow(item, index: idx, total: current.items.count, lookup: lookup)
                                        .onDrag {
                                            draggingItemID = item.id
                                            return NSItemProvider(object: item.id as NSString)
                                        }
                                        .onDrop(
                                            of: [UTType.text],
                                            delegate: DraftItemDropDelegate(
                                                targetItemID: item.id,
                                                draggingItemID: $draggingItemID,
                                                onMove: { fromID, toID in
                                                    moveItem(fromID: fromID, toID: toID)
                                                }
                                            )
                                        )
                                    if idx < current.items.count - 1 {
                                        Divider().overlay(WurdaColor.border)
                                    }
                                }
                            }
                        }
                    }

                    HStack(spacing: WurdaSpace.s3) {
                        Button("Add a word") {
                            addQuery = ""
                            freeText = ""
                            showAddSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(WurdaColor.accent)

                        Picker("Divider", selection: Binding(
                            get: { current.separator },
                            set: { newSep in
                                draft?.separator = newSep
                                if let d = draft {
                                    appState.updateDraft(d)
                                    scheduleRecompute(d)
                                }
                            }
                        )) {
                            ForEach(DraftSeparator.allCases) { sep in
                                Text(sep.displayName).tag(sep)
                            }
                        }
                        .frame(maxWidth: 200)

                        Spacer()

                        if !renderedRunes.isEmpty {
                            ShareLink(item: "\(renderedRunes)\n\(DraftHelpers.transliteration(for: current.items))\n(reconstructed)") {
                                Label("Share", systemImage: "square.and.arrow.up")
                            }
                        }
                    }

                    if !sharedInscriptions.isEmpty || !staveGroups.isEmpty {
                        SectionCard(title: "Compare with a real one") {
                            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                                ForEach(sharedInscriptions.prefix(3)) { match in
                                    Button {
                                        macModel.openInscriptionInCarved(match.inscriptionId)
                                    } label: {
                                        Text("\(match.signum) shares \(match.matchedWords.count) of these words: \(match.matchedWords.joined(separator: ", ")).")
                                            .font(WurdaTypography.body)
                                            .foregroundStyle(WurdaColor.textPrimary)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .buttonStyle(.plain)
                                    .wurdaPointerHover()
                                }

                                ForEach(staveGroups) { group in
                                    Text("\(group.words.joined(separator: " and ")) alliterate on \(group.label).")
                                        .font(WurdaTypography.body)
                                        .foregroundStyle(WurdaColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .wurdaSelectableText()
                                }

                                if !sharedInscriptions.isEmpty {
                                    Text(AppFormatting.rundataCredit)
                                        .font(WurdaTypography.small)
                                        .foregroundStyle(WurdaColor.textMuted)
                                }
                            }
                        }
                    }

                    Text("Drag any row to reorder. The app does not check grammar.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
            }
            .padding(.horizontal, WurdaSpace.s6)
            .padding(.vertical, WurdaSpace.s5)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .sheet(isPresented: $showAddSheet) {
            addWordSheet
        }
        .task(id: draftID) {
            if let existing = appState.drafts.first(where: { $0.id == draftID }) {
                draft = existing
                scheduleRecompute(existing)
            }
        }
        .onDisappear {
            recomputeTask?.cancel()
            recomputeTask = nil
        }
    }

    private func itemRow(
        _ item: DraftItem,
        index: Int,
        total: Int,
        lookup: [String: WordIndex.Entry]
    ) -> some View {
        let missingEntry = item.entryId.map { lookup[$0] == nil } ?? false
        let subtitle: String = {
            if let entryId = item.entryId {
                if let entry = lookup[entryId] {
                    if let slot = item.slot, !slot.isEmpty {
                        return "\(entry.gloss), \(slot)"
                    }
                    return entry.gloss
                }
                return "Missing from current dictionary pack (\(entryId))"
            }
            return "Word not in dictionary"
        }()

        return HStack(alignment: .center, spacing: WurdaSpace.s2) {
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(WurdaColor.textMuted)
                .help("Drag to reorder")

            VStack(alignment: .leading, spacing: 2) {
                Text(WurdaTypography.lemmaDisplayString(item.text))
                    .font(WurdaTypography.lemmaList)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .wurdaSelectableText()
                Text(subtitle)
                    .font(WurdaTypography.small)
                    .foregroundStyle(missingEntry ? WurdaColor.accent : WurdaColor.textSecondary)
                    .wurdaSelectableText()
                if item.lineBreakAfter {
                    Text("Line break after")
                        .font(WurdaTypography.label)
                        .foregroundStyle(WurdaColor.textMuted)
                }
            }
            Spacer()
            Menu {
                if index > 0 {
                    Button("Move up") { moveItem(from: index, to: index - 1) }
                }
                if index < total - 1 {
                    Button("Move down") { moveItem(from: index, to: index + 1) }
                }
                Button(item.lineBreakAfter ? "Remove line break" : "Line break after") {
                    toggleLineBreak(at: index)
                }
                Button("Remove", role: .destructive) {
                    removeItem(at: index)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(WurdaColor.textMuted)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .padding(.vertical, WurdaSpace.s2)
        .background(draggingItemID == item.id ? WurdaColor.bgHover.opacity(0.6) : Color.clear)
        .contentShape(Rectangle())
    }

    private var addWordSheet: some View {
        let q = addQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matches = (appState.wordIndex?.entries ?? [])
            .filter { q.isEmpty ? false : ($0.lemma.lowercased().contains(q) || $0.gloss.lowercased().contains(q)) }
            .prefix(30)

        return VStack(alignment: .leading, spacing: WurdaSpace.s3) {
            HStack {
                Text("Add a word")
                    .font(WurdaTypography.heading)
                Spacer()
                Button("Cancel") { showAddSheet = false }
            }

            HStack {
                TextField("Your own \(AppConfig.current.languageName) word", text: $freeText)
                Button("Add") {
                    let cleaned = freeText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !cleaned.isEmpty else { return }
                    appendItem(.free(id: "item-\(UUID().uuidString.lowercased())", text: cleaned, lineBreakAfter: false))
                    showAddSheet = false
                }
                .disabled(freeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            Divider()

            FocusableSearchField(
                text: $addQuery,
                prompt: "Search dictionary",
                isFocused: $isAddSearchFocused,
                onSubmit: {}
            )

            List(Array(matches)) { entry in
                Button {
                    appendItem(.entry(
                        id: "item-\(UUID().uuidString.lowercased())",
                        entryId: entry.id,
                        form: entry.lemma.replacingOccurrences(of: "*", with: ""),
                        slot: "headword",
                        lineBreakAfter: false
                    ))
                    showAddSheet = false
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(WurdaTypography.lemmaDisplayString(AppFormatting.displayLemma(entry.lemma, attested: entry.attested)))
                            .font(WurdaTypography.lemmaList)
                            .foregroundStyle(WurdaColor.textPrimary)
                        Text(entry.gloss)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(WurdaSpace.s4)
        .frame(width: 460, height: 500)
        .background(WurdaColor.bgPage)
    }

    private func appendItem(_ item: DraftItem) {
        draft?.items.append(item)
        if let d = draft {
            appState.updateDraft(d)
            scheduleRecompute(d)
        }
    }

    private func removeItem(at index: Int) {
        draft?.items.remove(at: index)
        if let d = draft {
            appState.updateDraft(d)
            scheduleRecompute(d)
        }
    }

    private func moveItem(from: Int, to: Int) {
        guard var current = draft else { return }
        let next = DraftReorderHelper.move(items: current.items, from: from, to: to)
        guard next != current.items else { return }
        current.items = next
        draft = current
        appState.updateDraft(current)
        scheduleRecompute(current)
    }

    private func moveItem(fromID: String, toID: String) {
        guard let current = draft,
              let from = current.items.firstIndex(where: { $0.id == fromID }),
              let to = current.items.firstIndex(where: { $0.id == toID }) else {
            return
        }
        moveItem(from: from, to: to)
    }

    private func toggleLineBreak(at index: Int) {
        guard var current = draft, current.items.indices.contains(index) else { return }
        current.items[index] = current.items[index].withLineBreakAfter(!current.items[index].lineBreakAfter)
        draft = current
        appState.updateDraft(current)
        scheduleRecompute(current)
    }

    private func scheduleRecompute(_ current: DraftRecord) {
        recomputeTask?.cancel()
        recomputeTask = Task {
            await recompute(current)
        }
    }

    private func recompute(_ current: DraftRecord) async {
        guard let engine = appState.engine else { return }
        let lines = DraftHelpers.groupIntoLines(current.items)
        var runeLines: [String] = []
        var totalRunes = 0
        for line in lines {
            guard !Task.isCancelled else { return }
            let lineText = line.map(\.text).joined(separator: " ")
            if let res = try? await engine.write(WriteRequest(
                textOrId: lineText,
                pairing: "gem-pro.elder-futhark",
                separator: current.separator.sdkSeparator,
                trace: false
            )) {
                guard !Task.isCancelled else { return }
                runeLines.append(res.text)
                totalRunes += DraftHelpers.countRunesWithoutSeparators(res.text)
            }
        }
        guard !Task.isCancelled else { return }
        renderedRunes = runeLines.joined(separator: "\n")
        runeCount = totalRunes
        macModel.activeToolRunes = renderedRunes.isEmpty ? nil : renderedRunes

        var attByEntry: [String: (label: String, attestations: [Attestation])] = [:]
        var stavesByID: [String: StaveInfo] = [:]
        for item in current.items {
            guard !Task.isCancelled else { return }
            if let entryId = item.entryId, attByEntry[entryId] == nil {
                if let att = try? await engine.attestations(entryId) {
                    guard !Task.isCancelled else { return }
                    let cleanLabel = item.text.replacingOccurrences(of: "*", with: "")
                    attByEntry[entryId] = (label: cleanLabel, attestations: att.attestations)
                }
            }
            if let allit = try? await engine.alliterate(AlliterateRequest(word: item.text, language: AppConfig.current.languageCode, limit: 1)) {
                guard !Task.isCancelled else { return }
                stavesByID[item.id] = allit.stave
            }
        }
        guard !Task.isCancelled else { return }
        sharedInscriptions = DraftHelpers.findSharedInscriptions(attestationsByEntry: attByEntry)
        staveGroups = DraftHelpers.buildStaveGroups(items: current.items, stavesByItemID: stavesByID)
    }
}

private struct DraftItemDropDelegate: DropDelegate {
    let targetItemID: String
    @Binding var draggingItemID: String?
    let onMove: (String, String) -> Void

    func dropEntered(info: DropInfo) {
        guard let draggingItemID, draggingItemID != targetItemID else { return }
        onMove(draggingItemID, targetItemID)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingItemID = nil
        return true
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }
}

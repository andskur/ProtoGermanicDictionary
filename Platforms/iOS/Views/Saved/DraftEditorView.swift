import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct DraftEditorView: View {
    @Bindable var appState: AppState
    let draftID: String

    @State private var draft: DraftRecord?
    @State private var renderedRunes = ""
    @State private var runeCount = 0
    @State private var sharedInscriptions: [DraftHelpers.SharedInscriptionMatch] = []
    @State private var staveGroups: [DraftHelpers.StaveGroup] = []
    @State private var showAddSheet = false
    @State private var addQuery = ""
    @State private var freeText = ""

    public init(appState: AppState, draftID: String) {
        self.appState = appState
        self.draftID = draftID
    }

    private var entriesByID: [String: WordIndex.Entry] {
        Dictionary(uniqueKeysWithValues: (appState.wordIndex?.entries ?? []).map { ($0.id, $0) })
    }

    public var body: some View {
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
                    .font(WurdaTypography.title)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .submitLabel(.done)
                    .onSubmit {
                        KeyboardDismissal.dismiss()
                    }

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
                                    if idx < current.items.count - 1 {
                                        Divider().overlay(WurdaColor.border)
                                    }
                                }
                            }
                        }
                    }

                    HStack(spacing: WurdaSpace.s3) {
                        Button {
                            addQuery = ""
                            freeText = ""
                            showAddSheet = true
                        } label: {
                            Text("Add a word")
                                .font(WurdaTypography.bodySemibold)
                                .foregroundStyle(WurdaColor.onAccent)
                                .padding(.horizontal, WurdaSpace.s4)
                                .frame(minHeight: WurdaLayout.minTouchTarget)
                                .background(RoundedRectangle(cornerRadius: WurdaRadius.control).fill(WurdaColor.accent))
                        }
                        .buttonStyle(.plain)

                        Menu {
                            ForEach(DraftSeparator.allCases) { sep in
                                Button(sep.displayName) {
                                    draft?.separator = sep
                                    if let d = draft {
                                        appState.updateDraft(d)
                                        Task { await recompute(d) }
                                    }
                                }
                            }
                        } label: {
                            Text("Divider: \(current.separator.label)")
                                .font(WurdaTypography.bodySemibold)
                                .foregroundStyle(WurdaColor.textPrimary)
                                .padding(.horizontal, WurdaSpace.s4)
                                .frame(minHeight: WurdaLayout.minTouchTarget)
                                .background(RoundedRectangle(cornerRadius: WurdaRadius.control).fill(WurdaColor.bgCard))
                                .overlay(RoundedRectangle(cornerRadius: WurdaRadius.control).stroke(WurdaColor.border, lineWidth: 1))
                        }
                    }

                    if !sharedInscriptions.isEmpty || !staveGroups.isEmpty {
                        SectionCard(title: "Compare with a real one") {
                            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                                ForEach(sharedInscriptions.prefix(3)) { match in
                                    NavigationLink(value: InscriptionRoute(idOrSignum: match.inscriptionId)) {
                                        Text("\(match.signum) shares \(match.matchedWords.count) of these words: \(match.matchedWords.joined(separator: ", ")).")
                                            .font(WurdaTypography.body)
                                            .foregroundStyle(WurdaColor.textPrimary)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .frame(maxWidth: .infinity, minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                                    }
                                    .buttonStyle(.plain)
                                }

                                ForEach(staveGroups) { group in
                                    Text("\(group.words.joined(separator: " and ")) alliterate on \(group.label).")
                                        .font(WurdaTypography.body)
                                        .foregroundStyle(WurdaColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }

                                if !sharedInscriptions.isEmpty {
                                    Text(AppFormatting.rundataCredit)
                                        .font(WurdaTypography.small)
                                        .foregroundStyle(WurdaColor.textMuted)
                                }
                            }
                        }
                    }

                    Text("The app does not check grammar.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                } else {
                    Text("Draft not found.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
            }
            .padding(.horizontal, WurdaSpace.s4)
            .padding(.vertical, WurdaSpace.s3)
            .frame(maxWidth: 700, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(WurdaColor.bgPage.ignoresSafeArea())
        .scrollDismissesKeyboard(.immediately)
        .dismissKeyboardOnBackgroundTap()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let current = draft, !renderedRunes.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: "\(renderedRunes)\n\(DraftHelpers.transliteration(for: current.items))\n(reconstructed)") {
                        Text("Share")
                            .font(WurdaTypography.bodySemibold)
                            .foregroundStyle(WurdaColor.accent)
                    }
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            addWordSheet
        }
        .task(id: draftID) {
            if let existing = appState.drafts.first(where: { $0.id == draftID }) {
                draft = existing
                await recompute(existing)
            }
        }
        .onDisappear {
            KeyboardDismissal.dismiss()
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
            VStack(alignment: .leading, spacing: 2) {
                Text(WurdaTypography.lemmaDisplayString(item.text))
                    .font(WurdaTypography.lemmaList)
                    .foregroundStyle(WurdaColor.textPrimary)
                Text(subtitle)
                    .font(WurdaTypography.small)
                    .foregroundStyle(missingEntry ? WurdaColor.accent : WurdaColor.textSecondary)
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
                Image(systemName: "line.3.horizontal")
                    .foregroundStyle(WurdaColor.textMuted)
                    .frame(minWidth: WurdaLayout.minTouchTarget, minHeight: WurdaLayout.minTouchTarget)
            }
            .accessibilityLabel("Options for \(item.text)")
        }
        .padding(.vertical, WurdaSpace.s2)
    }

    private var addWordSheet: some View {
        let q = addQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matches = (appState.wordIndex?.entries ?? [])
            .filter { q.isEmpty ? false : ($0.lemma.lowercased().contains(q) || $0.gloss.lowercased().contains(q)) }
            .prefix(30)

        return NavigationStack {
            List {
                Section("Your own word") {
                    HStack {
                        TextField("\(AppConfig.current.languageName) word", text: $freeText)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .onSubmit {
                                KeyboardDismissal.dismiss()
                            }
                        Button("Add") {
                            let cleaned = freeText.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !cleaned.isEmpty else { return }
                            KeyboardDismissal.dismiss()
                            appendItem(.free(id: "item-\(UUID().uuidString.lowercased())", text: cleaned, lineBreakAfter: false))
                            showAddSheet = false
                        }
                        .disabled(freeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                Section("From the dictionary") {
                    if q.isEmpty {
                        Text("Type a word or meaning to search.")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                    } else {
                        ForEach(Array(matches)) { entry in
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
                                .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                            }
                        }
                    }
                }
            }
            .searchable(text: $addQuery, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search dictionary")
            .onSubmit(of: .search) { KeyboardDismissal.dismiss() }
            .scrollDismissesKeyboard(.immediately)
            .dismissKeyboardOnBackgroundTap()
            .navigationTitle("Add a word")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        KeyboardDismissal.dismiss()
                        showAddSheet = false
                    }
                }
            }
        }
    }

    private func appendItem(_ item: DraftItem) {
        draft?.items.append(item)
        if let d = draft {
            appState.updateDraft(d)
            Task { await recompute(d) }
        }
    }

    private func removeItem(at index: Int) {
        draft?.items.remove(at: index)
        if let d = draft {
            appState.updateDraft(d)
            Task { await recompute(d) }
        }
    }

    private func moveItem(from: Int, to: Int) {
        guard var current = draft, from != to, current.items.indices.contains(from), current.items.indices.contains(to) else { return }
        let moved = current.items.remove(at: from)
        current.items.insert(moved, at: to)
        draft = current
        appState.updateDraft(current)
        Task { await recompute(current) }
    }

    private func toggleLineBreak(at index: Int) {
        guard var current = draft, current.items.indices.contains(index) else { return }
        current.items[index] = current.items[index].withLineBreakAfter(!current.items[index].lineBreakAfter)
        draft = current
        appState.updateDraft(current)
        Task { await recompute(current) }
    }

    private func recompute(_ current: DraftRecord) async {
        guard let engine = appState.engine else { return }
        let lines = DraftHelpers.groupIntoLines(current.items)
        var runeLines: [String] = []
        var totalRunes = 0
        for line in lines {
            let lineText = line.map(\.text).joined(separator: " ")
            if let res = try? await engine.write(WriteRequest(
                textOrId: lineText,
                pairing: "gem-pro.elder-futhark",
                separator: current.separator.sdkSeparator,
                trace: false
            )) {
                runeLines.append(res.text)
                totalRunes += DraftHelpers.countRunesWithoutSeparators(res.text)
            }
        }
        renderedRunes = runeLines.joined(separator: "\n")
        runeCount = totalRunes

        var attByEntry: [String: (label: String, attestations: [Attestation])] = [:]
        var stavesByID: [String: StaveInfo] = [:]
        for item in current.items {
            if let entryId = item.entryId, attByEntry[entryId] == nil {
                if let att = try? await engine.attestations(entryId) {
                    let cleanLabel = item.text.replacingOccurrences(of: "*", with: "")
                    attByEntry[entryId] = (label: cleanLabel, attestations: att.attestations)
                }
            }
            if let allit = try? await engine.alliterate(AlliterateRequest(word: item.text, language: "gem-pro", limit: 1)) {
                stavesByID[item.id] = allit.stave
            }
        }
        sharedInscriptions = DraftHelpers.findSharedInscriptions(attestationsByEntry: attByEntry)
        staveGroups = DraftHelpers.buildStaveGroups(items: current.items, stavesByItemID: stavesByID)
    }
}

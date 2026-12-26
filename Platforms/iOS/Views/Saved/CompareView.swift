import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct CompareView: View {
    @Bindable var appState: AppState
    @State private var wordIDs: [String]
    @State private var payload: ComparePayload?
    @State private var errorMessage: String?
    @State private var isLoading = false
    @State private var showAddSheet = false
    @State private var addQuery = ""

    private let minWords = 2
    private let maxWords = 8

    public init(appState: AppState, initialWords: [String]) {
        self.appState = appState
        self._wordIDs = State(initialValue: Array(initialWords.prefix(8)))
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                Text("Compare")
                    .font(WurdaTypography.title)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                if wordIDs.count < minWords {
                    Text("Choose at least 2 words to compare (up to 8).")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                } else if isLoading && payload == nil {
                    ProgressView("Comparing...")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, WurdaSpace.s5)
                } else if let errorMessage {
                    Text(errorMessage)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.accent)
                } else if let payload {
                    comparisonTable(payload)

                    if !payload.alliterationGroups.isEmpty {
                        VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                            ForEach(Array(payload.alliterationGroups.enumerated()), id: \.offset) { _, group in
                                if group.entryIds.count >= 2 {
                                    Text(alliterationSummary(group, words: payload.words))
                                        .font(WurdaTypography.body)
                                        .foregroundStyle(WurdaColor.textPrimary)
                                }
                            }
                        }
                    }

                    Text(AppFormatting.rundataCredit)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
            }
            .padding(.horizontal, WurdaSpace.s4)
            .padding(.vertical, WurdaSpace.s3)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(WurdaColor.bgPage.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add word") {
                    addQuery = ""
                    showAddSheet = true
                }
                .disabled(wordIDs.count >= maxWords)
                .font(WurdaTypography.bodySemibold)
                .foregroundStyle(wordIDs.count >= maxWords ? WurdaColor.textMuted : WurdaColor.accent)
            }
        }
        .sheet(isPresented: $showAddSheet) {
            addWordSheet
        }
        .task(id: wordIDs) {
            await loadComparison()
        }
    }

    private func comparisonTable(_ payload: ComparePayload) -> some View {
        let colWidth: CGFloat = 112
        let labelWidth: CGFloat = 96
        let useStickyLabels = payload.words.count > 3

        let rows: [(String, (CompareWord) -> String, Bool)] = [
            ("Runes", { $0.runes ?? "\u{2013}" }, true),
            ("Meaning", { $0.meaning }, false),
            ("Class", { AppFormatting.humanClassLine(pos: $0.pos, gender: $0.gender?.rawValue, wordClass: $0.class) }, false),
            ("Alliterates on", { $0.stave.map { $0.kind == .vowel ? "a vowel" : $0.value } ?? "\u{2013}" }, false),
            ("Rhymes on", { $0.rime.map { "-\($0.nucleus)\($0.coda)-" } ?? "\u{2013}" }, false),
            ("Carved on", { word in
                if word.attestations.isEmpty { return "none found" }
                return word.attestations.map { att in
                    let cleanForm = AppFormatting.cleanRundataText(att.form)
                    return att.kind == .compound ? "\(att.signum) (in \(cleanForm))" : att.signum
                }.joined(separator: ", ")
            }, false),
            ("Nominative", { $0.cases.nominative.isEmpty ? "\u{2013}" : $0.cases.nominative.joined(separator: ", ") }, false),
            ("Accusative", { $0.cases.accusative.isEmpty ? "\u{2013}" : $0.cases.accusative.joined(separator: ", ") }, false),
            ("Genitive", { $0.cases.genitive.isEmpty ? "\u{2013}" : $0.cases.genitive.joined(separator: ", ") }, false),
            ("Dative", { $0.cases.dative.isEmpty ? "\u{2013}" : $0.cases.dative.joined(separator: ", ") }, false),
        ]

        return HStack(alignment: .top, spacing: 0) {
            if useStickyLabels {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(width: labelWidth, height: 68)
                    ForEach(rows, id: \.0) { row in
                        Divider().overlay(WurdaColor.border)
                        Text(row.0)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .frame(minHeight: 50, alignment: .leading)
                            .frame(width: labelWidth, alignment: .leading)
                            .padding(.trailing, WurdaSpace.s2)
                    }
                }
                .background(WurdaColor.bgPage)
            }

            ScrollView(.horizontal, showsIndicators: useStickyLabels) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: WurdaSpace.s3) {
                        ForEach(payload.words, id: \.entryId) { word in
                            VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                                HStack(alignment: .firstTextBaseline, spacing: 4) {
                                    Text(WurdaTypography.lemmaDisplayString(AppFormatting.displayLemma(word.lemma, label: word.label)))
                                        .font(WurdaTypography.lemmaList)
                                        .foregroundStyle(WurdaColor.textPrimary)
                                        .lineLimit(1)
                                    if wordIDs.count > minWords {
                                        Button {
                                            wordIDs.removeAll { $0 == word.entryId }
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundStyle(WurdaColor.textMuted)
                                                .font(.caption)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("Remove \(word.lemma)")
                                    }
                                }
                                LabelPill(AppFormatting.attestationStatus(for: word.label))
                            }
                            .frame(width: colWidth, height: 68, alignment: .topLeading)
                        }
                    }

                    ForEach(rows, id: \.0) { row in
                        Divider().overlay(WurdaColor.border)
                        VStack(alignment: .leading, spacing: 2) {
                            if !useStickyLabels {
                                Text(row.0)
                                    .font(WurdaTypography.label)
                                    .foregroundStyle(WurdaColor.textSecondary)
                                    .padding(.top, WurdaSpace.s2)
                            }
                            HStack(alignment: .top, spacing: WurdaSpace.s3) {
                                ForEach(payload.words, id: \.entryId) { word in
                                    let val = row.1(word)
                                    Group {
                                        if row.2 && val != "\u{2013}" {
                                            Text(val)
                                                .wurdaRunicFont(baseSize: WurdaFontMetrics.bodySize, relativeTo: .body)
                                        } else {
                                            Text(WurdaTypography.lemmaDisplayString(val))
                                                .font(WurdaTypography.body)
                                        }
                                    }
                                    .foregroundStyle(WurdaColor.textPrimary)
                                    .textSelection(.enabled)
                                    .frame(minHeight: useStickyLabels ? 50 : 32, alignment: .topLeading)
                                    .frame(width: colWidth, alignment: .topLeading)
                                    .padding(.vertical, useStickyLabels ? WurdaSpace.s2 : WurdaSpace.s1)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func alliterationSummary(_ group: CompareAlliterationGroup, words: [CompareWord]) -> String {
        let byID = Dictionary(uniqueKeysWithValues: words.map { ($0.entryId, $0) })
        let names = group.entryIds.map { id in
            byID[id].map { $0.lemma.replacingOccurrences(of: "*", with: "") } ?? id
        }
        let staveLabel = group.isVowel ? "a vowel" : group.stave
        return "\(names.joined(separator: " and ")) alliterate on \(staveLabel)."
    }

    private var addWordSheet: some View {
        let q = addQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = (appState.wordIndex?.entries ?? [])
            .filter { entry in
                guard !wordIDs.contains(entry.id) else { return false }
                if q.isEmpty { return true }
                return entry.lemma.lowercased().contains(q) || entry.gloss.lowercased().contains(q)
            }
            .prefix(40)

        return NavigationStack {
            List(Array(filtered)) { entry in
                Button {
                    KeyboardDismissal.dismiss()
                    if wordIDs.count < maxWords {
                        wordIDs.append(entry.id)
                    }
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
            .searchable(text: $addQuery, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search word or meaning")
            .onSubmit(of: .search) { KeyboardDismissal.dismiss() }
            .scrollDismissesKeyboard(.immediately)
            .dismissKeyboardOnBackgroundTap()
            .navigationTitle("Add word to compare")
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

    private func loadComparison() async {
        guard wordIDs.count >= minWords, let engine = appState.engine else {
            payload = nil
            return
        }
        isLoading = true
        errorMessage = nil
        do {
            let res = try await engine.compare(CompareRequest(words: wordIDs, language: "gem-pro"))
            switch res {
            case .compared(let data):
                payload = data
            case .ambiguous:
                errorMessage = "One of the selected words is ambiguous."
            case .unknown:
                errorMessage = "Could not display comparison result."
            }
        } catch {
            errorMessage = "Could not compare these words."
        }
        isLoading = false
    }
}

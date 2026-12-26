import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct MacCompareView: View {
    @Bindable var appState: AppState
    @Bindable var macModel: MacAppModel

    @State private var payload: ComparePayload?
    @State private var errorMessage: String?
    @State private var isLoading = false
    @State private var showAddSheet = false
    @State private var addQuery = ""
    @FocusState private var isAddSearchFocused: Bool

    private let minWords = 2
    private let maxWords = 8

    public init(appState: AppState, macModel: MacAppModel) {
        self.appState = appState
        self.macModel = macModel
    }

    private var validSavedWordIDs: [String] {
        guard let entries = appState.wordIndex?.entries else { return [] }
        let validIDs = Set(entries.map(\.id))
        return appState.savedWords.map(\.entryId).filter { validIDs.contains($0) }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                HStack(spacing: WurdaSpace.s3) {
                    Text("\(macModel.compareQueue.count) of \(maxWords) words")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                    Spacer()
                    let loadableSaved = validSavedWordIDs
                    if macModel.compareQueue.count < minWords && loadableSaved.count >= minWords {
                        Button("Load saved words") {
                            macModel.compareQueue = Array(loadableSaved.prefix(maxWords))
                        }
                        .buttonStyle(.bordered)
                    }
                    Button("Add word") {
                        addQuery = ""
                        showAddSheet = true
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(WurdaColor.accent)
                    .disabled(macModel.compareQueue.count >= maxWords)
                }

                if macModel.compareQueue.count < minWords {
                    Text("Choose at least 2 words to compare side by side (up to 8). You can press Compare on any word page or use Add word above.")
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
                                        .wurdaSelectableText()
                                }
                            }
                        }
                    }

                    Text(AppFormatting.rundataCredit)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
            }
            .padding(.horizontal, WurdaSpace.s6)
            .padding(.vertical, WurdaSpace.s5)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(WurdaColor.bgPage)
        .sheet(isPresented: $showAddSheet) {
            addWordSheet
        }
        .onAppear {
            macModel.activeToolbarTitle = "Compare"
        }
        .task(id: macModel.compareQueue) {
            await loadComparison()
        }
    }

    private func comparisonTable(_ payload: ComparePayload) -> some View {
        let colWidth: CGFloat = 152
        let labelWidth: CGFloat = 124
        let headerHeight: CGFloat = 72

        let rows: [(String, (CompareWord) -> String, Bool, CGFloat)] = [
            ("Runes", { $0.runes ?? "\u{2013}" }, true, 48),
            ("Meaning", { $0.meaning }, false, 52),
            ("Class", { AppFormatting.humanClassLine(pos: $0.pos, gender: $0.gender?.rawValue, wordClass: $0.class) }, false, 56),
            ("Alliterates on", { $0.stave.map { $0.kind == .vowel ? "a vowel" : $0.value } ?? "\u{2013}" }, false, 44),
            ("Rhymes on", { $0.rime.map { "-\($0.nucleus)\($0.coda)-" } ?? "\u{2013}" }, false, 44),
            ("Carved on", { word in
                if word.attestations.isEmpty { return "none found" }
                return word.attestations.map { att in
                    let cleanForm = AppFormatting.cleanRundataText(att.form)
                    return att.kind == .compound ? "\(att.signum) (in \(cleanForm))" : att.signum
                }.joined(separator: ", ")
            }, false, 56),
            ("Nominative", { $0.cases.nominative.isEmpty ? "\u{2013}" : $0.cases.nominative.joined(separator: ", ") }, false, 52),
            ("Accusative", { $0.cases.accusative.isEmpty ? "\u{2013}" : $0.cases.accusative.joined(separator: ", ") }, false, 52),
            ("Genitive", { $0.cases.genitive.isEmpty ? "\u{2013}" : $0.cases.genitive.joined(separator: ", ") }, false, 56),
            ("Dative", { $0.cases.dative.isEmpty ? "\u{2013}" : $0.cases.dative.joined(separator: ", ") }, false, 52),
        ]

        return HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear.frame(width: labelWidth, height: headerHeight)
                ForEach(rows, id: \.0) { row in
                    Divider()
                        .overlay(WurdaColor.border)
                        .frame(width: labelWidth)
                    Text(row.0)
                        .font(WurdaTypography.small.weight(.semibold))
                        .foregroundStyle(WurdaColor.textSecondary)
                        .frame(width: labelWidth, height: row.3, alignment: .leading)
                        .padding(.trailing, WurdaSpace.s2)
                }
            }
            .frame(width: labelWidth, alignment: .leading)
            .fixedSize(horizontal: true, vertical: false)
            .background(WurdaColor.bgPage)

            ScrollView(.horizontal, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: WurdaSpace.s3) {
                        ForEach(payload.words, id: \.entryId) { word in
                            VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Button {
                                        macModel.openWordInWords(word.entryId)
                                    } label: {
                                        Text(WurdaTypography.lemmaDisplayString(AppFormatting.displayLemma(word.lemma, label: word.label)))
                                            .font(WurdaTypography.lemmaList)
                                            .foregroundStyle(WurdaColor.textPrimary)
                                            .lineLimit(1)
                                    }
                                    .buttonStyle(.plain)
                                    .wurdaPointerHover()

                                    Spacer(minLength: 2)

                                    if macModel.compareQueue.count > minWords {
                                        Button {
                                            macModel.compareQueue.removeAll { $0 == word.entryId }
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundStyle(WurdaColor.textMuted)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("Remove \(word.lemma)")
                                    }
                                }
                                LabelPill(AppFormatting.attestationStatus(for: word.label))
                            }
                            .frame(width: colWidth, height: headerHeight, alignment: .topLeading)
                        }
                    }

                    ForEach(rows, id: \.0) { row in
                        Divider().overlay(WurdaColor.border)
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
                                .lineLimit(2)
                                .minimumScaleFactor(0.85)
                                .wurdaSelectableText()
                                .frame(width: colWidth, height: row.3, alignment: .leading)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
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
                guard !macModel.compareQueue.contains(entry.id) else { return false }
                if q.isEmpty { return true }
                return entry.lemma.lowercased().contains(q) || entry.gloss.lowercased().contains(q)
            }
            .prefix(40)

        return VStack(alignment: .leading, spacing: WurdaSpace.s3) {
            HStack {
                Text("Add word to compare")
                    .font(WurdaTypography.heading)
                Spacer()
                Button("Cancel") { showAddSheet = false }
            }
            FocusableSearchField(
                text: $addQuery,
                prompt: "Search word or meaning",
                isFocused: $isAddSearchFocused,
                onSubmit: {}
            )
            List(Array(filtered)) { entry in
                Button {
                    macModel.addToCompareQueue(entry.id)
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
        .frame(width: 440, height: 480)
        .background(WurdaColor.bgPage)
    }

    private func loadComparison() async {
        guard macModel.compareQueue.count >= minWords, let engine = appState.engine else {
            payload = nil
            return
        }
        isLoading = true
        errorMessage = nil
        do {
            let res = try await engine.compare(CompareRequest(
                words: macModel.compareQueue,
                language: AppConfig.current.languageCode
            ))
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

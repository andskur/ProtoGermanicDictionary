import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct WordDetailView: View {
    @Bindable var appState: AppState
    let entryIDOrLemma: String

    @State private var detail: EntryDetail?
    @State private var ambiguous: [EntrySummary] = []
    @State private var paradigmData: ParadigmGridBuilder.ViewData?
    @State private var descendantsResult: DescendantsResult?
    @State private var isLoading = true
    @State private var loadError: String?
    @State private var showWhyRunes = false
    @State private var showDraftPicker = false
    @State private var draftConfirmation: String?

    public init(appState: AppState, entryIDOrLemma: String) {
        self.appState = appState
        self.entryIDOrLemma = entryIDOrLemma
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                if isLoading {
                    ProgressView("Loading word...")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, WurdaSpace.s6)
                } else if let loadError {
                    Text(loadError)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.accent)
                } else if !ambiguous.isEmpty {
                    ambiguousList
                } else if let detail {
                    wordContent(detail)
                }
            }
            .padding(.horizontal, WurdaSpace.s4)
            .padding(.vertical, WurdaSpace.s3)
            .frame(maxWidth: 700, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(WurdaColor.bgPage.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let detail {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        appState.toggleSaved(detail.id)
                    } label: {
                        Label(
                            appState.isSaved(detail.id) ? "Saved" : "Save",
                            systemImage: appState.isSaved(detail.id) ? "bookmark.fill" : "bookmark"
                        )
                        .labelStyle(.titleAndIcon)
                        .font(WurdaTypography.bodySemibold)
                        .foregroundStyle(WurdaColor.accent)
                    }
                }
            }
        }
        .sheet(isPresented: $showDraftPicker) {
            if let detail, let paradigmData {
                draftFormPickerSheet(detail: detail, paradigmData: paradigmData)
            }
        }
        .task(id: entryIDOrLemma) {
            await loadWord()
        }
    }

    private var ambiguousList: some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s3) {
            Text("Several entries match \u{201C}\(entryIDOrLemma)\u{201D}")
                .font(WurdaTypography.heading)
                .foregroundStyle(WurdaColor.textPrimary)

            ForEach(ambiguous, id: \.id) { item in
                NavigationLink(value: WordRoute(idOrLemma: item.id)) {
                    ResultRow(
                        lemma: AppFormatting.displayLemma(item.lemma, label: item.label),
                        gloss: item.glossPreview,
                        partOfSpeech: AppFormatting.humanClassLine(pos: item.pos, gender: item.gender, wordClass: item.class),
                        status: AppFormatting.attestationStatus(for: item.label)
                    )
                }
                .buttonStyle(.plain)
                Divider().overlay(WurdaColor.border)
            }
        }
    }

    @ViewBuilder
    private func wordContent(_ detail: EntryDetail) -> some View {
        let lemmaText = AppFormatting.displayLemma(detail.lemma, label: detail.label)
        let classLine = AppFormatting.humanClassLine(pos: detail.pos, gender: detail.gender, wordClass: detail.class)
        let primaryGloss = detail.senses.first?.glosses.first?.text ?? ""

        // 1. Headword and label
        HeadwordHeader(
            lemma: detail.lemma,
            status: AppFormatting.attestationStatus(for: detail.label),
            classLine: classLine
        )

        // 2. Meaning(s)
        VStack(alignment: .leading, spacing: WurdaSpace.s1) {
            ForEach(Array(detail.senses.enumerated()), id: \.element.id) { idx, sense in
                let glossText = sense.glosses.map(\.text).joined(separator: "; ")
                if !glossText.isEmpty {
                    Text(detail.senses.count > 1 ? "\(idx + 1). \(glossText)" : glossText)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
        }

        // 3. Runes with "Why these runes"
        if let runes = detail.runes, !runes.text.isEmpty {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                RunePanel(
                    runes: runes.text,
                    transliteration: runes.transliteration,
                    scriptName: "Elder Futhark",
                    status: AppFormatting.attestationStatus(for: runes.label),
                    actionTitle: showWhyRunes ? "Hide rune notes" : "Why these runes",
                    action: { showWhyRunes.toggle() }
                )

                if showWhyRunes {
                    SectionCard(title: "Why these runes", isAside: true) {
                        if runes.trace.isEmpty {
                            Text("Elder Futhark spelling generated by the Wurda engine.")
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textSecondary)
                        } else {
                            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                                ForEach(Array(runes.trace.enumerated()), id: \.offset) { _, step in
                                    Text(AppFormatting.formatTraceLine(step))
                                        .font(WurdaTypography.small)
                                        .foregroundStyle(WurdaColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
            }
        }

        // 4. Real carvings ("Carved on")
        if let attestations = detail.attestations, !attestations.isEmpty {
            SectionCard(title: "Carved on") {
                VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                    ForEach(Array(attestations.enumerated()), id: \.offset) { idx, att in
                        NavigationLink(value: InscriptionRoute(idOrSignum: att.inscriptionId)) {
                            VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                                if let runes = att.runes, !runes.isEmpty {
                                    Text(runes)
                                        .wurdaRunicFont(baseSize: WurdaFontMetrics.bodySize, relativeTo: .body)
                                        .foregroundStyle(WurdaColor.textPrimary)
                                        .lineLimit(2)
                                }
                                let carvedLabel: String = {
                                    let form = att.kind == .compound ? att.matchedForm : att.tokenRaw
                                    return att.kind == .compound
                                        ? "Carved: in \(form) (\(att.signum))"
                                        : "Carved: \(form) (\(att.signum))"
                                }()
                                Text(carvedLabel)
                                    .font(WurdaTypography.small.weight(.semibold))
                                    .foregroundStyle(WurdaColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                let objectLabel = att.objectTypeEn ?? "Inscription"
                                let place = AppFormatting.formatCompactAttestationPlace(signum: att.signum, rawFindPlace: att.findPlace)
                                let dating = AppFormatting.formatDatingEn(att.dating)
                                Text([
                                    "\(objectLabel) (\(att.signum))",
                                    place,
                                    dating.isEmpty ? nil : dating,
                                ].compactMap { $0 }.joined(separator: ", "))
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if idx < attestations.count - 1 {
                            Divider().overlay(WurdaColor.border)
                        }
                    }

                    Text(AppFormatting.rundataCredit)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
            }
        }

        // 5. All forms (plain selectable text, NEVER buttons)
        if let paradigmData, !paradigmData.isEmpty {
            SectionCard(title: "Forms") {
                VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                    Text("Every form in the table is reconstructed.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)

                    if !paradigmData.summary.isEmpty {
                        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                            ForEach(paradigmData.summary) { item in
                                HStack(alignment: .firstTextBaseline, spacing: WurdaSpace.s3) {
                                    Text(item.label)
                                        .font(WurdaTypography.small)
                                        .fontWeight(.medium)
                                        .foregroundStyle(WurdaColor.textSecondary)
                                        .frame(width: 118, alignment: .leading)
                                    plainSelectableForms(detail: detail, lemmaText: lemmaText, slotLabel: item.label, forms: item.forms)
                                }
                            }
                        }
                    }

                    ForEach(paradigmData.tables) { table in
                        if let title = table.title {
                            Text(title)
                                .font(WurdaTypography.bodySemibold)
                                .foregroundStyle(WurdaColor.textPrimary)
                                .padding(.top, WurdaSpace.s1)
                        }
                        ScrollView(.horizontal, showsIndicators: true) {
                            Grid(alignment: .leading, horizontalSpacing: WurdaSpace.s4, verticalSpacing: WurdaSpace.s2) {
                                GridRow {
                                    Text(table.cornerHeader)
                                        .wurdaSectionHeadingStyle()
                                    ForEach(table.columns, id: \.self) { col in
                                        Text(col)
                                            .wurdaSectionHeadingStyle()
                                    }
                                }
                                Divider().gridCellUnsizedAxes(.horizontal).overlay(WurdaColor.border)
                                ForEach(Array(table.rows.enumerated()), id: \.element.id) { rowIdx, row in
                                    GridRow {
                                        Text(row.label)
                                            .font(WurdaTypography.small)
                                            .fontWeight(.medium)
                                            .foregroundStyle(WurdaColor.textSecondary)
                                        ForEach(Array(row.cells.enumerated()), id: \.offset) { colIdx, cellForms in
                                            let colName = colIdx < table.columns.count ? table.columns[colIdx] : ""
                                            let slotLabel = [table.title, row.label, colName].compactMap { $0 }.joined(separator: ", ").lowercased()
                                            plainSelectableForms(detail: detail, lemmaText: lemmaText, slotLabel: slotLabel, forms: cellForms)
                                        }
                                    }
                                    if rowIdx < table.rows.count - 1 {
                                        Divider().gridCellUnsizedAxes(.horizontal).overlay(WurdaColor.border)
                                    }
                                }
                            }
                            .padding(.vertical, WurdaSpace.s1)
                        }
                    }

                    if !paradigmData.leftover.isEmpty {
                        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                            ForEach(paradigmData.leftover) { row in
                                HStack(alignment: .firstTextBaseline, spacing: WurdaSpace.s3) {
                                    Text(row.label.capitalized)
                                        .font(WurdaTypography.small)
                                        .fontWeight(.medium)
                                        .foregroundStyle(WurdaColor.textSecondary)
                                        .frame(width: 118, alignment: .leading)
                                    plainSelectableForms(detail: detail, lemmaText: lemmaText, slotLabel: row.label, forms: row.forms)
                                }
                                Divider().overlay(WurdaColor.border)
                            }
                        }
                    }

                    if let draftConfirmation {
                        Text(draftConfirmation)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.labelAttestedFg)
                    }

                    Button {
                        showDraftPicker = true
                    } label: {
                        Text("Add a form to a draft")
                            .font(WurdaTypography.bodySemibold)
                            .foregroundStyle(WurdaColor.accent)
                            .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            }
        }

        // 6. Descendants (2-level preview)
        if let descendantsResult, !descendantsResult.nodes.isEmpty {
            SectionCard(title: "Descendants") {
                VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                    DescendantsTree(
                        nodes: AppFormatting.mapMergedDescendants(descendantsResult.nodes),
                        maxDepth: 2,
                        collapsible: false
                    )

                    NavigationLink(value: DescendantsRoute(
                        entryID: detail.id,
                        lemma: lemmaText,
                        gloss: primaryGloss,
                        attested: detail.label.kind == .attested
                    )) {
                        Text("Open the full tree (\(descendantsResult.languageCount) \(descendantsResult.languageCount == 1 ? "language" : "languages"))")
                            .font(WurdaTypography.bodySemibold)
                            .foregroundStyle(WurdaColor.accent)
                            .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            }
        }

        // 7. Etymology and source with Wiktionary link
        SectionCard(title: "Etymology") {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                if let etyText = detail.etymology.text, !etyText.isEmpty {
                    Text(etyText)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                } else {
                    Text("No etymology note in this pack.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }

                if let src = detail.sources.first {
                    VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                        let pageLabel = src.page ?? detail.lemma
                        Text("Source: Wiktionary, \(pageLabel), CC BY-SA 4.0.")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textMuted)
                            .fixedSize(horizontal: false, vertical: true)

                        if let urlString = src.url, let url = URL(string: urlString) {
                            Link("View on Wiktionary", destination: url)
                                .font(WurdaTypography.small.weight(.semibold))
                                .foregroundStyle(WurdaColor.accent)
                                .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                        }
                    }
                }

                Divider().overlay(WurdaColor.border)

                Link("Report a mistake", destination: IssueReportURL.build(entryID: detail.id))
                    .font(WurdaTypography.small.weight(.semibold))
                    .foregroundStyle(WurdaColor.accent)
                    .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private func plainSelectableForms(
        detail: EntryDetail,
        lemmaText: String,
        slotLabel: String,
        forms: [ParadigmForm]
    ) -> some View {
        if forms.isEmpty {
            Text("\u{2013}")
                .font(WurdaTypography.lemmaForm)
                .foregroundStyle(WurdaColor.textMuted)
                .accessibilityLabel("missing")
        } else {
            let joined = forms.map { WurdaTypography.lemmaDisplayString($0.form) }.joined(separator: ", ")
            Text(joined)
                .font(WurdaTypography.lemmaForm)
                .foregroundStyle(WurdaColor.textPrimary)
                .textSelection(.enabled)
                .contextMenu {
                    ForEach(forms, id: \.form) { item in
                        Button {
                            appState.stageFormForDraft(entryID: detail.id, lemma: lemmaText, form: item.form, slot: slotLabel)
                            draftConfirmation = appState.lastDraftNotice
                        } label: {
                            Label("Add \(item.form) to draft", systemImage: "plus.circle")
                        }
                    }
                }
        }
    }

    private func draftFormPickerSheet(detail: EntryDetail, paradigmData: ParadigmGridBuilder.ViewData) -> some View {
        let lemmaText = AppFormatting.displayLemma(detail.lemma, label: detail.label)
        let choices = paradigmData.allSlots.flatMap { slot in
            slot.forms.map { (slot: slot.label, form: $0.form) }
        }
        return NavigationStack {
            List(Array(choices.enumerated()), id: \.offset) { _, choice in
                Button {
                    appState.stageFormForDraft(entryID: detail.id, lemma: lemmaText, form: choice.form, slot: choice.slot)
                    draftConfirmation = appState.lastDraftNotice
                    showDraftPicker = false
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(WurdaTypography.lemmaDisplayString(choice.form))
                            .font(WurdaTypography.lemmaList)
                            .foregroundStyle(WurdaColor.textPrimary)
                        Text(choice.slot)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                    }
                    .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                }
            }
            .navigationTitle("Add a form")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showDraftPicker = false }
                }
            }
        }
    }

    private func loadWord() async {
        isLoading = true
        loadError = nil
        ambiguous = []
        detail = nil
        paradigmData = nil
        descendantsResult = nil
        guard let engine = appState.engine else {
            loadError = "Dictionary engine is unavailable."
            isLoading = false
            return
        }

        do {
            let result = try await engine.entry(EntryRequest(idOrLemma: entryIDOrLemma, language: "gem-pro", withRunes: true))
            switch result {
            case .found(let found):
                detail = found
                async let paradigmTask = try? engine.paradigm(found.id)
                async let descendantsTask = try? engine.descendants(found.id)
                let (paradigm, desc) = await (paradigmTask, descendantsTask)
                if let paradigm {
                    paradigmData = ParadigmGridBuilder.build(rows: paradigm.rows)
                }
                descendantsResult = desc
            case .ambiguous(let summaries):
                ambiguous = summaries
            case .unknown:
                loadError = "This entry format is not supported by this version of the app."
            }
        } catch {
            loadError = "Could not open this word."
        }
        isLoading = false
    }
}

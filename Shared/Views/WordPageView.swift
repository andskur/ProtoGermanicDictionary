import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

/// Shared word detail page rendered in one column on narrow panes (including all iPhones)
/// and two columns on wide iPad and Mac panes.
public struct WordPageView: View {
    @Bindable var appState: AppState
    let entryIDOrLemma: String
    let allowTwoColumns: Bool
    let showsInlineSaveButton: Bool
    let onOpenWord: (String) -> Void
    let onOpenInscription: (String) -> Void
    let onOpenDescendants: (DescendantsRoute) -> Void
    let onLoadedDetail: ((EntryDetail?) -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var detail: EntryDetail?
    @State private var ambiguous: [EntrySummary] = []
    @State private var paradigmData: ParadigmGridBuilder.ViewData?
    @State private var descendantsResult: DescendantsResult?
    @State private var isLoading = true
    @State private var loadError: String?
    @State private var showWhyRunes = false
    @State private var showDraftPicker = false
    @State private var draftConfirmation: String?

    public init(
        appState: AppState,
        entryIDOrLemma: String,
        allowTwoColumns: Bool,
        showsInlineSaveButton: Bool = false,
        onOpenWord: @escaping (String) -> Void,
        onOpenInscription: @escaping (String) -> Void,
        onOpenDescendants: @escaping (DescendantsRoute) -> Void,
        onLoadedDetail: ((EntryDetail?) -> Void)? = nil
    ) {
        self.appState = appState
        self.entryIDOrLemma = entryIDOrLemma
        self.allowTwoColumns = allowTwoColumns
        self.showsInlineSaveButton = showsInlineSaveButton
        self.onOpenWord = onOpenWord
        self.onOpenInscription = onOpenInscription
        self.onOpenDescendants = onOpenDescendants
        self.onLoadedDetail = onLoadedDetail
    }

    public var body: some View {
        GeometryReader { proxy in
            let hasLeftCards: Bool = {
                guard let detail else { return false }
                let hasRunes = detail.runes.map { !$0.text.isEmpty } ?? false
                let hasForms = paradigmData.map { !$0.isEmpty } ?? false
                return hasRunes || hasForms
            }()
            let useTwoColumns = WordPageLayout.usesTwoColumns(
                availableWidth: proxy.size.width,
                allowTwoColumns: allowTwoColumns,
                isAccessibilitySize: dynamicTypeSize.isAccessibilitySize,
                hasLeftColumnCards: hasLeftCards
            )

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
                        if useTwoColumns {
                            wideWordContent(detail)
                        } else {
                            narrowWordContent(detail)
                        }
                    }
                }
                .padding(.horizontal, useTwoColumns ? WurdaSpace.s5 : WurdaSpace.s4)
                .padding(.vertical, useTwoColumns ? WurdaSpace.s4 : WurdaSpace.s3)
                .frame(maxWidth: useTwoColumns ? 1100 : 700, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .scrollDismissesKeyboard(.immediately)
            .background(WurdaColor.bgPage)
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
                Button {
                    onOpenWord(item.id)
                } label: {
                    ResultRow(
                        lemma: AppFormatting.displayLemma(item.lemma, label: item.label),
                        gloss: item.glossPreview,
                        partOfSpeech: AppFormatting.humanClassLine(pos: item.pos, gender: item.gender, wordClass: item.class),
                        status: AppFormatting.attestationStatus(for: item.label)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .wurdaPointerHover()
                Divider().overlay(WurdaColor.border)
            }
        }
    }

    @ViewBuilder
    private func wideWordContent(_ detail: EntryDetail) -> some View {
        let lemmaText = AppFormatting.displayLemma(detail.lemma, label: detail.label)
        let classLine = AppFormatting.humanClassLine(pos: detail.pos, gender: detail.gender, wordClass: detail.class)
        let status = AppFormatting.attestationStatus(for: detail.label)
        let primaryGloss = detail.senses.first?.glosses.first?.text ?? ""

        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
            HStack(alignment: .firstTextBaseline, spacing: WurdaSpace.s3) {
                Text(WurdaTypography.lemmaDisplayString(lemmaText))
                    .font(WurdaTypography.headword)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .wurdaSelectableText()
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityLabel("\(lemmaText), \(status.displayName)")

                LabelPill(status)

                if showsInlineSaveButton {
                    Spacer(minLength: WurdaSpace.s2)
                    inlineSaveButton(for: detail)
                }
            }

            if !classLine.isEmpty {
                Text(classLine)
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .wurdaSelectableText()
            }

            meaningsBlock(detail)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        HStack(alignment: .top, spacing: WurdaSpace.s4) {
            // Left column: Runes and Forms
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                if let runes = detail.runes, !runes.text.isEmpty {
                    runesBlock(runes)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("word-card-runes")
                }

                if let paradigmData, !paradigmData.isEmpty {
                    formsCard(detail: detail, lemmaText: lemmaText, paradigmData: paradigmData)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("word-card-forms")
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)

            // Right column: Carved on, Descendants, and Etymology
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                if let attestations = detail.attestations, !attestations.isEmpty {
                    carvedOnCard(attestations)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("word-card-carved-on")
                }

                if let descendantsResult, !descendantsResult.nodes.isEmpty {
                    descendantsCard(
                        detail: detail,
                        lemmaText: lemmaText,
                        primaryGloss: primaryGloss,
                        descendantsResult: descendantsResult
                    )
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("word-card-descendants")
                }

                etymologyCard(detail)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("word-card-etymology")
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func narrowWordContent(_ detail: EntryDetail) -> some View {
        let lemmaText = AppFormatting.displayLemma(detail.lemma, label: detail.label)
        let classLine = AppFormatting.humanClassLine(pos: detail.pos, gender: detail.gender, wordClass: detail.class)
        let primaryGloss = detail.senses.first?.glosses.first?.text ?? ""

        // 1. Headword and label
        if showsInlineSaveButton {
            HStack(alignment: .top, spacing: WurdaSpace.s2) {
                HeadwordHeader(
                    lemma: detail.lemma,
                    status: AppFormatting.attestationStatus(for: detail.label),
                    classLine: classLine
                )
                Spacer(minLength: WurdaSpace.s2)
                inlineSaveButton(for: detail)
            }
        } else {
            HeadwordHeader(
                lemma: detail.lemma,
                status: AppFormatting.attestationStatus(for: detail.label),
                classLine: classLine
            )
        }

        // 2. Meaning(s)
        meaningsBlock(detail)

        // 3. Runes with "Why these runes"
        if let runes = detail.runes, !runes.text.isEmpty {
            runesBlock(runes)
        }

        // 4. Real carvings ("Carved on")
        if let attestations = detail.attestations, !attestations.isEmpty {
            carvedOnCard(attestations)
        }

        // 5. All forms (plain selectable text, never buttons)
        if let paradigmData, !paradigmData.isEmpty {
            formsCard(detail: detail, lemmaText: lemmaText, paradigmData: paradigmData)
        }

        // 6. Descendants (2-level preview)
        if let descendantsResult, !descendantsResult.nodes.isEmpty {
            descendantsCard(
                detail: detail,
                lemmaText: lemmaText,
                primaryGloss: primaryGloss,
                descendantsResult: descendantsResult
            )
        }

        // 7. Etymology and source with Wiktionary link
        etymologyCard(detail)
    }

    private func inlineSaveButton(for detail: EntryDetail) -> some View {
        let isSaved = appState.isSaved(detail.id)
        return Button {
            appState.toggleSaved(detail.id)
        } label: {
            Label(
                isSaved ? "Saved" : "Save",
                systemImage: isSaved ? "bookmark.fill" : "bookmark"
            )
            .labelStyle(.titleAndIcon)
            .font(WurdaTypography.bodySemibold)
            .foregroundStyle(WurdaColor.accent)
            .padding(.horizontal, WurdaSpace.s3)
            .frame(minHeight: WurdaLayout.minTouchTarget)
            .background(
                Capsule()
                    .fill(WurdaColor.bgCard)
            )
            .overlay(
                Capsule()
                    .stroke(WurdaColor.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .wurdaPointerHover()
        .accessibilityIdentifier("word-inline-save-button")
    }

    private func meaningsBlock(_ detail: EntryDetail) -> some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s1) {
            ForEach(Array(detail.senses.enumerated()), id: \.element.id) { idx, sense in
                let glossText = sense.glosses.map(\.text).joined(separator: "; ")
                if !glossText.isEmpty {
                    Text(detail.senses.count > 1 ? "\(idx + 1). \(glossText)" : glossText)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .wurdaSelectableText()
                }
            }
        }
    }

    private func runesBlock(_ runes: WriteResult) -> some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
            RunePanel(
                runes: runes.text,
                transliteration: runes.transliteration,
                scriptName: AppConfig.current.scriptName,
                status: AppFormatting.attestationStatus(for: runes.label),
                actionTitle: showWhyRunes ? "Hide rune notes" : "Why these runes",
                action: { showWhyRunes.toggle() }
            )

            if showWhyRunes {
                SectionCard(title: "Why these runes", isAside: true) {
                    let notes = AppFormatting.formatRuneNotes(from: runes)
                    VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                        ForEach(Array(notes.enumerated()), id: \.offset) { _, note in
                            Text(note)
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .wurdaSelectableText()
                        }
                    }
                }
            }
        }
    }

    private func carvedOnCard(_ attestations: [Attestation]) -> some View {
        SectionCard(title: "Carved on") {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                ForEach(Array(attestations.enumerated()), id: \.offset) { idx, att in
                    Button {
                        onOpenInscription(att.inscriptionId)
                    } label: {
                        VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                            if let runes = att.runes, !runes.isEmpty {
                                Text(runes)
                                    .wurdaRunicFont(baseSize: WurdaFontMetrics.bodySize, relativeTo: .body)
                                    .foregroundStyle(WurdaColor.textPrimary)
                                    .lineLimit(2)
                            }
                            let carvedLabel: String = {
                                let form = AppFormatting.cleanAttestationForm(att)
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
                    .wurdaPointerHover()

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

    private func formsCard(
        detail: EntryDetail,
        lemmaText: String,
        paradigmData: ParadigmGridBuilder.ViewData
    ) -> some View {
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
                .wurdaPointerHover()
            }
        }
    }

    private func descendantsCard(
        detail: EntryDetail,
        lemmaText: String,
        primaryGloss: String,
        descendantsResult: DescendantsResult
    ) -> some View {
        SectionCard(title: "Descendants") {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                DescendantsTree(
                    nodes: AppFormatting.mapMergedDescendants(descendantsResult.nodes),
                    maxDepth: 2,
                    collapsible: false
                )

                Button {
                    onOpenDescendants(DescendantsRoute(
                        entryID: detail.id,
                        lemma: lemmaText,
                        gloss: primaryGloss,
                        attested: detail.label.kind == .attested
                    ))
                } label: {
                    Text("Open the full tree (\(descendantsResult.languageCount) \(descendantsResult.languageCount == 1 ? "language" : "languages"))")
                        .font(WurdaTypography.bodySemibold)
                        .foregroundStyle(WurdaColor.accent)
                        .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                }
                .buttonStyle(.plain)
                .wurdaPointerHover()
            }
        }
    }

    private func etymologyCard(_ detail: EntryDetail) -> some View {
        SectionCard(title: "Etymology") {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                if let etyText = detail.etymology.text, !etyText.isEmpty {
                    Text(etyText)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .wurdaSelectableText()
                } else {
                    Text("No etymology note in this pack.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }

                if let src = detail.sources.first {
                    VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                        let pageLabel = src.page ?? detail.lemma
                        Text("Source: Wiktionary, \(pageLabel), \(AppConfig.current.wiktionaryLicenseName).")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textMuted)
                            .fixedSize(horizontal: false, vertical: true)

                        if let urlString = src.url, let url = URL(string: urlString) {
                            Link("View on Wiktionary", destination: url)
                                .font(WurdaTypography.small.weight(.semibold))
                                .foregroundStyle(WurdaColor.accent)
                                .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                                .wurdaPointerHover()
                        }
                    }
                }

                Divider().overlay(WurdaColor.border)

                Link("Report a mistake", destination: IssueReportURL.build(entryID: detail.id))
                    .font(WurdaTypography.small.weight(.semibold))
                    .foregroundStyle(WurdaColor.accent)
                    .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                    .wurdaPointerHover()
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
                .wurdaSelectableText()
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
            .wurdaInlineNavigationTitleDisplayMode()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showDraftPicker = false }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 420)
        #endif
    }

    private func loadWord() async {
        isLoading = true
        loadError = nil
        ambiguous = []
        detail = nil
        paradigmData = nil
        descendantsResult = nil
        showWhyRunes = false
        showDraftPicker = false
        draftConfirmation = nil
        onLoadedDetail?(nil)

        guard let engine = appState.engine else {
            loadError = "Dictionary engine is unavailable."
            isLoading = false
            return
        }

        do {
            let result = try await engine.entry(EntryRequest(idOrLemma: entryIDOrLemma, language: AppConfig.current.languageCode, withRunes: true))
            switch result {
            case .found(let found):
                detail = found
                onLoadedDetail?(found)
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

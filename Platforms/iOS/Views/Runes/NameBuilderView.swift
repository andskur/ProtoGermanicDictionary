import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct NameBuilderView: View {
    @Bindable var appState: AppState

    @State private var elements: NameElementsResult?
    @State private var firstSelection = "wulfa"
    @State private var secondSelection = "harjaz"
    @State private var isFemale = false
    @State private var nameResult: NameResult?
    @State private var errorMessage: String?
    @State private var showFirstPicker = false
    @State private var showSecondPicker = false
    @State private var pickerQuery = ""

    public init(appState: AppState) {
        self.appState = appState
    }

    private var selectedFirstItem: NameElementListItem? {
        guard let elements else { return nil }
        return elements.firstElements.first { item in
            matchesElement(item.forms, lemma: item.lemma, query: firstSelection)
        }
    }

    private var selectedSecondItem: NameSecondElementListItem? {
        guard let elements else { return nil }
        return elements.secondElements.first { item in
            item.endingForm == secondSelection || item.lemma.replacingOccurrences(of: "*", with: "") == secondSelection
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s4) {
            HStack(spacing: WurdaSpace.s3) {
                Button {
                    pickerQuery = ""
                    showFirstPicker = true
                } label: {
                    elementCard(
                        title: "First part",
                        form: selectedFirstItem.map { "\($0.forms.first ?? $0.lemma)-" } ?? "\(firstSelection)-",
                        gloss: selectedFirstItem?.glossPreview ?? ""
                    )
                }
                .buttonStyle(.plain)

                Button {
                    pickerQuery = ""
                    showSecondPicker = true
                } label: {
                    let displaySecond = selectedSecondItem.map { item in
                        isFemale ? "-\(item.femaleEnding ?? item.endingForm)" : "-\(item.endingForm)"
                    } ?? "-\(secondSelection)"
                    elementCard(
                        title: "Second part",
                        form: displaySecond,
                        gloss: selectedSecondItem?.glossPreview ?? ""
                    )
                }
                .buttonStyle(.plain)
            }

            Toggle(isOn: $isFemale) {
                Text("Women\u{2019}s form")
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textPrimary)
            }
            .tint(WurdaColor.accent)
            .frame(minHeight: WurdaLayout.minTouchTarget)

            if let errorMessage {
                Text(errorMessage)
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.accent)
            } else if let result = nameResult {
                let status = mapNameStatus(result.label)
                RunePanel(
                    runes: result.runes.text,
                    transliteration: result.name,
                    scriptName: result.classLabel,
                    badgeText: status.displayName,
                    badgeTone: status.labelTone
                )

                SectionCard(title: "What it is built from") {
                    VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                        Text(builtFromSummary(result))
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)

                        ForEach(Array(result.warnings.enumerated()), id: \.offset) { _, warning in
                            Text(warning.message)
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                if let citation = result.inscriptions.first {
                    NavigationLink(value: InscriptionRoute(idOrSignum: citation.inscriptionId)) {
                        SectionCard(title: "A name that was carved") {
                            VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                                Text("\(citation.carvedForm) on \(citation.object ?? "inscription") (\(citation.signum)).")
                                    .font(WurdaTypography.body)
                                    .foregroundStyle(WurdaColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                if !citation.carvedRunes.isEmpty {
                                    Text(citation.carvedRunes)
                                        .wurdaRunicFont(baseSize: WurdaFontMetrics.bodySize, relativeTo: .body)
                                        .foregroundStyle(WurdaColor.textPrimary)
                                }
                                Text(AppFormatting.rundataCredit)
                                    .font(WurdaTypography.small)
                                    .foregroundStyle(WurdaColor.textMuted)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                } else {
                    NavigationLink(value: InscriptionRoute(idOrSignum: "DR 12")) {
                        SectionCard(title: "A name that was carved") {
                            VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                                Text("hlewa- \u{201C}fame\u{201D} + -gastiz \u{201C}stranger, guest\u{201D} gives Hlewagastiz, on the Gallehus horn (DR 12).")
                                    .font(WurdaTypography.body)
                                    .foregroundStyle(WurdaColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(AppFormatting.rundataCredit)
                                    .font(WurdaTypography.small)
                                    .foregroundStyle(WurdaColor.textMuted)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(isPresented: $showFirstPicker) {
            firstPickerSheet
        }
        .sheet(isPresented: $showSecondPicker) {
            secondPickerSheet
        }
        .task {
            await loadElementsIfNeeded()
            await rebuildName()
        }
        .onChange(of: firstSelection) { _, _ in
            Task { await rebuildName() }
        }
        .onChange(of: secondSelection) { _, _ in
            Task { await rebuildName() }
        }
        .onChange(of: isFemale) { _, _ in
            Task { await rebuildName() }
        }
    }

    private func elementCard(title: String, form: String, gloss: String) -> some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s1) {
            Text(title)
                .font(WurdaTypography.small)
                .foregroundStyle(WurdaColor.textSecondary)
            Text(WurdaTypography.lemmaDisplayString(form))
                .font(WurdaTypography.lemmaList)
                .foregroundStyle(WurdaColor.textPrimary)
                .lineLimit(1)
            if !gloss.isEmpty {
                Text(gloss)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textMuted)
                    .lineLimit(1)
            }
        }
        .padding(WurdaSpace.s4)
        .frame(maxWidth: .infinity, minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                .fill(WurdaColor.bgCard)
        )
        .overlay(
            RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                .stroke(WurdaColor.border, lineWidth: 1)
        )
    }

    private var firstPickerSheet: some View {
        let items = (elements?.firstElements ?? []).filter { item in
            let q = pickerQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if q.isEmpty { return true }
            return item.lemma.lowercased().contains(q)
                || item.glossPreview.lowercased().contains(q)
                || item.forms.contains { $0.lowercased().contains(q) }
        }
        return NavigationStack {
            List(items, id: \.entryId) { item in
                Button {
                    KeyboardDismissal.dismiss()
                    firstSelection = item.forms.first ?? item.lemma.replacingOccurrences(of: "*", with: "")
                    showFirstPicker = false
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(item.forms.first ?? item.lemma)-")
                            .font(WurdaTypography.lemmaList)
                            .foregroundStyle(WurdaColor.textPrimary)
                        Text(item.glossPreview)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                    }
                    .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                }
            }
            .searchable(text: $pickerQuery, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search first element")
            .onSubmit(of: .search) { KeyboardDismissal.dismiss() }
            .scrollDismissesKeyboard(.immediately)
            .dismissKeyboardOnBackgroundTap()
            .navigationTitle("First part")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        KeyboardDismissal.dismiss()
                        showFirstPicker = false
                    }
                }
            }
        }
    }

    private var secondPickerSheet: some View {
        let items = (elements?.secondElements ?? []).filter { item in
            let q = pickerQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if q.isEmpty { return true }
            return item.lemma.lowercased().contains(q)
                || item.endingForm.lowercased().contains(q)
                || item.glossPreview.lowercased().contains(q)
        }
        return NavigationStack {
            List(items, id: \.entryId) { item in
                Button {
                    KeyboardDismissal.dismiss()
                    secondSelection = item.endingForm
                    showSecondPicker = false
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("-\(isFemale ? (item.femaleEnding ?? item.endingForm) : item.endingForm)")
                            .font(WurdaTypography.lemmaList)
                            .foregroundStyle(WurdaColor.textPrimary)
                        Text(item.glossPreview)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                    }
                    .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                }
            }
            .searchable(text: $pickerQuery, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search second element")
            .onSubmit(of: .search) { KeyboardDismissal.dismiss() }
            .scrollDismissesKeyboard(.immediately)
            .dismissKeyboardOnBackgroundTap()
            .navigationTitle("Second part")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        KeyboardDismissal.dismiss()
                        showSecondPicker = false
                    }
                }
            }
        }
    }

    private func builtFromSummary(_ result: NameResult) -> String {
        let statusLine: String
        switch result.label {
        case .attested:
            statusLine = "This whole name is attested in the runic inscriptions."
        case .known:
            statusLine = "This whole name is known from the dictionary."
        case .new:
            statusLine = "Both parts are attested in names. The whole name is new: no inscription here carries it."
        case .guessed, .unknown:
            statusLine = "This combination is guessed from the selected parts."
        }
        return "\(result.first.form)- \u{201C}\(result.first.glossPreview)\u{201D} + -\(result.second.form) \u{201C}\(result.second.glossPreview)\u{201D}. \(statusLine)"
    }

    private func mapNameStatus(_ kind: NameLabelKind) -> WurdaNameStatus {
        switch kind {
        case .attested: return .attested
        case .known: return .known
        case .new: return .new
        case .guessed, .unknown: return .guessed
        }
    }

    private func matchesElement(_ forms: [String], lemma: String, query: String) -> Bool {
        let q = query.lowercased()
        let cleanLemma = lemma.replacingOccurrences(of: "*", with: "").lowercased()
        return cleanLemma == q || forms.contains { $0.lowercased() == q }
    }

    private func loadElementsIfNeeded() async {
        guard elements == nil, let engine = appState.engine else { return }
        elements = try? await engine.nameElements()
    }

    private func rebuildName() async {
        guard let engine = appState.engine else { return }
        do {
            nameResult = try await engine.buildName(
                first: firstSelection,
                second: secondSelection,
                female: isFemale
            )
            errorMessage = nil
        } catch {
            nameResult = nil
            errorMessage = "Could not build a name from these two parts."
        }
    }
}

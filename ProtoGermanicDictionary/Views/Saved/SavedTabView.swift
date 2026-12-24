import SwiftUI
import UniformTypeIdentifiers
import WurdaDesign
import WurdaDesignUI

public struct JSONExportDocument: FileDocument {
    public static var readableContentTypes: [UTType] { [.json] }
    public var data: Data

    public init(data: Data) {
        self.data = data
    }

    public init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    public func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

public struct CompareRoute: Hashable, Sendable {
    public let entryIDs: [String]
    public init(entryIDs: [String]) {
        self.entryIDs = entryIDs
    }
}

public struct DraftRoute: Hashable, Sendable {
    public let draftID: String
    public init(draftID: String) {
        self.draftID = draftID
    }
}

public struct SavedTabView: View {
    public enum Mode: String, CaseIterable, Identifiable, Sendable {
        case words = "Words"
        case drafts = "Drafts"
        public var id: String { rawValue }
    }

    @Bindable var appState: AppState
    @State private var mode: Mode = .words
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var exportDoc = JSONExportDocument(data: Data())
    @State private var statusMessage: String?
    @State private var statusIsError = false
    @State private var createdDraftID: String?

    public init(appState: AppState) {
        self.appState = appState
    }

    private var entriesByID: [String: WordIndex.Entry] {
        Dictionary(uniqueKeysWithValues: (appState.wordIndex?.entries ?? []).map { ($0.id, $0) })
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                    Text("Saved")
                        .font(WurdaTypography.title)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)

                    Picker("Saved mode", selection: $mode) {
                        ForEach(Mode.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    if let statusMessage {
                        Text(statusMessage)
                            .font(WurdaTypography.small)
                            .foregroundStyle(statusIsError ? WurdaColor.accent : WurdaColor.labelAttestedFg)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    switch mode {
                    case .words:
                        wordsSection
                    case .drafts:
                        draftsSection
                    }
                }
                .padding(.horizontal, WurdaSpace.s4)
                .padding(.top, WurdaSpace.s3)
                .padding(.bottom, WurdaSpace.s6)
                .frame(maxWidth: 700, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .scrollDismissesKeyboard(.immediately)
            .dismissKeyboardOnBackgroundTap()
            .toolbar(.hidden, for: .navigationBar)
            .onChange(of: mode) { _, _ in
                KeyboardDismissal.dismiss()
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
            .navigationDestination(for: CompareRoute.self) { route in
                CompareView(appState: appState, initialWords: route.entryIDs)
            }
            .navigationDestination(for: DraftRoute.self) { route in
                DraftEditorView(appState: appState, draftID: route.draftID)
            }
            .navigationDestination(item: $createdDraftID) { id in
                DraftEditorView(appState: appState, draftID: id)
            }
            .fileExporter(
                isPresented: $showExporter,
                document: exportDoc,
                contentType: .json,
                defaultFilename: "wurda-saved-words"
            ) { result in
                if case .failure(let error) = result {
                    statusMessage = "Export failed: \(error.localizedDescription)"
                    statusIsError = true
                } else {
                    statusMessage = "Exported saved words and drafts."
                    statusIsError = false
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
        }
    }

    @ViewBuilder
    private var wordsSection: some View {
        let lookup = entriesByID
        if appState.savedWords.isEmpty {
            Text("No saved words yet. Open any word and tap Save to keep it here.")
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.textSecondary)
                .padding(.vertical, WurdaSpace.s2)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(appState.savedWords.enumerated()), id: \.element.entryId) { idx, record in
                    if let entry = lookup[record.entryId] {
                        HStack(alignment: .center, spacing: WurdaSpace.s2) {
                            NavigationLink(value: WordRoute(idOrLemma: entry.id)) {
                                ResultRow(
                                    lemma: AppFormatting.displayLemma(entry.lemma, attested: entry.attested),
                                    gloss: entry.gloss,
                                    partOfSpeech: AppFormatting.humanClassLine(pos: entry.pos, gender: nil, wordClass: entry.wordClass),
                                    status: AppFormatting.attestationStatus(attested: entry.attested)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                appState.removeSaved(record.entryId)
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(WurdaColor.textMuted)
                                    .frame(minWidth: WurdaLayout.minTouchTarget, minHeight: WurdaLayout.minTouchTarget)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove \(entry.lemma)")
                        }
                    } else {
                        HStack(alignment: .center, spacing: WurdaSpace.s2) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(record.entryId)
                                    .font(WurdaTypography.lemmaList)
                                    .foregroundStyle(WurdaColor.textPrimary)
                                Text("Missing from current dictionary pack")
                                    .font(WurdaTypography.small)
                                    .foregroundStyle(WurdaColor.accent)
                            }
                            Spacer()
                            Button {
                                appState.removeSaved(record.entryId)
                            } label: {
                                Text("Remove")
                                    .font(WurdaTypography.small.weight(.semibold))
                                    .foregroundStyle(WurdaColor.accent)
                                    .frame(minHeight: WurdaLayout.minTouchTarget)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.vertical, WurdaSpace.s3)
                    }

                    if idx < appState.savedWords.count - 1 {
                        Divider().overlay(WurdaColor.border)
                    }
                }
            }
        }

        Text("Saved words stay on this device. There is no account.")
            .font(WurdaTypography.small)
            .foregroundStyle(WurdaColor.textSecondary)

        let validIDs = appState.savedWords.map(\.entryId).filter { lookup[$0] != nil }
        if validIDs.count >= 2 {
            NavigationLink(value: CompareRoute(entryIDs: Array(validIDs.prefix(8)))) {
                Text("Compare these words")
                    .font(WurdaTypography.bodySemibold)
                    .foregroundStyle(WurdaColor.accent)
                    .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
            }
            .buttonStyle(.plain)
        }

        HStack(spacing: WurdaSpace.s3) {
            Button {
                do {
                    exportDoc = JSONExportDocument(data: try appState.exportJSONData())
                    showExporter = true
                } catch {
                    statusMessage = "Could not build export file."
                    statusIsError = true
                }
            } label: {
                Text("Export")
                    .font(WurdaTypography.bodySemibold)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .padding(.horizontal, WurdaSpace.s5)
                    .frame(minHeight: WurdaLayout.minTouchTarget)
                    .background(RoundedRectangle(cornerRadius: WurdaRadius.control).fill(WurdaColor.bgCard))
                    .overlay(RoundedRectangle(cornerRadius: WurdaRadius.control).stroke(WurdaColor.border, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button {
                showImporter = true
            } label: {
                Text("Import")
                    .font(WurdaTypography.bodySemibold)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .padding(.horizontal, WurdaSpace.s5)
                    .frame(minHeight: WurdaLayout.minTouchTarget)
                    .background(RoundedRectangle(cornerRadius: WurdaRadius.control).fill(WurdaColor.bgCard))
                    .overlay(RoundedRectangle(cornerRadius: WurdaRadius.control).stroke(WurdaColor.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var draftsSection: some View {
        Button {
            let created = appState.createDraft(name: "Untitled draft")
            createdDraftID = created.id
        } label: {
            Text("New draft")
                .font(WurdaTypography.bodySemibold)
                .foregroundStyle(WurdaColor.onAccent)
                .padding(.horizontal, WurdaSpace.s4)
                .frame(minHeight: WurdaLayout.minTouchTarget)
                .background(RoundedRectangle(cornerRadius: WurdaRadius.control).fill(WurdaColor.accent))
        }
        .buttonStyle(.plain)

        if appState.drafts.isEmpty {
            Text("No drafts yet. Build a runic inscription from dictionary words or your own words.")
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.textSecondary)
                .padding(.vertical, WurdaSpace.s2)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(appState.drafts.enumerated()), id: \.element.id) { idx, draft in
                    HStack {
                        NavigationLink(value: DraftRoute(draftID: draft.id)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(draft.name.isEmpty ? "Untitled draft" : draft.name)
                                    .font(WurdaTypography.lemmaList)
                                    .foregroundStyle(WurdaColor.textPrimary)
                                let preview = DraftHelpers.transliteration(for: draft.items)
                                Text(preview.isEmpty ? "Empty draft" : preview)
                                    .font(WurdaTypography.small)
                                    .foregroundStyle(WurdaColor.textSecondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                            .padding(.vertical, WurdaSpace.s2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            appState.removeDraft(draft.id)
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(WurdaColor.textMuted)
                                .frame(minWidth: WurdaLayout.minTouchTarget, minHeight: WurdaLayout.minTouchTarget)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Delete draft \(draft.name)")
                    }
                    if idx < appState.drafts.count - 1 {
                        Divider().overlay(WurdaColor.border)
                    }
                }
            }
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            statusMessage = "Import failed: \(error.localizedDescription)"
            statusIsError = true
        case .success(let urls):
            guard let url = urls.first else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped { url.stopAccessingSecurityScopedResource() }
            }
            guard let data = try? Data(contentsOf: url) else {
                statusMessage = "Could not open the selected file. Nothing was changed."
                statusIsError = true
                return
            }
            switch appState.importJSONData(data) {
            case .success(_, _, let summary):
                statusMessage = summary.message
                statusIsError = false
            case .failure(let message):
                statusMessage = message
                statusIsError = true
            }
        }
    }
}

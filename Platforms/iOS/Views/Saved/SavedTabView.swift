import SwiftUI
import UIKit
import UniformTypeIdentifiers
import WurdaDesign
import WurdaDesignUI

public struct SavedTabView: View {
    public enum Mode: String, CaseIterable, Identifiable, Sendable {
        case words = "Words"
        case drafts = "Drafts"
        public var id: String { rawValue }
    }

    private enum PadDetailSelection: Equatable, Sendable {
        case word(String)
        case compare([String])
        case draft(String)
    }

    private enum SavedCompactRoute: Hashable, Sendable {
        case word(String)
        case inscription(String)
        case descendants(DescendantsRoute)
        case compare([String])
        case draft(String)
    }

    @Bindable var appState: AppState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var mode: Mode = .words
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var exportDoc = JSONExportDocument(data: Data())
    @State private var statusMessage: String?
    @State private var statusIsError = false
    @State private var padSelection: PadDetailSelection?
    @State private var detailPath: [DetailPushRoute] = []
    @State private var compactPath: [SavedCompactRoute] = []

    public init(appState: AppState) {
        self.appState = appState
    }

    private var isRegularPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad && horizontalSizeClass == .regular
    }

    private var entriesByID: [String: WordIndex.Entry] {
        Dictionary(uniqueKeysWithValues: (appState.wordIndex?.entries ?? []).map { ($0.id, $0) })
    }

    private var effectivePadSelection: PadDetailSelection? {
        let lookup = entriesByID
        switch mode {
        case .words:
            if case .compare(let ids) = padSelection {
                return .compare(ids)
            }
            if case .word(let id) = padSelection, appState.savedWords.contains(where: { $0.entryId == id && lookup[id] != nil }) {
                return .word(id)
            }
            if let firstValid = appState.savedWords.first(where: { lookup[$0.entryId] != nil })?.entryId {
                return .word(firstValid)
            }
            return nil
        case .drafts:
            if case .draft(let id) = padSelection, appState.drafts.contains(where: { $0.id == id }) {
                return .draft(id)
            }
            if let firstDraft = appState.drafts.first?.id {
                return .draft(firstDraft)
            }
            return nil
        }
    }

    public var body: some View {
        Group {
            if isRegularPad {
                regularSplitBody
            } else {
                compactStackBody
            }
        }
        .onChange(of: mode) { _, _ in
            KeyboardDismissal.dismiss()
            detailPath = []
        }
        .onChange(of: isRegularPad) { wasRegular, nowRegular in
            guard wasRegular != nowRegular else { return }
            if nowRegular {
                transitionSavedToRegular()
            } else {
                transitionSavedToCompact()
            }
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

    private var regularSplitBody: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            ScrollView {
                sidebarContent(isRegularSplit: true)
                    .padding(.horizontal, WurdaSpace.s4)
                    .padding(.top, WurdaSpace.s3)
                    .padding(.bottom, WurdaSpace.s6)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .scrollDismissesKeyboard(.immediately)
            .dismissKeyboardOnBackgroundTap()
            .toolbar(removing: .sidebarToggle)
            .toolbar(.hidden, for: .navigationBar)
            .navigationSplitViewColumnWidth(min: 320, ideal: 350, max: 390)
        } detail: {
            NavigationStack(path: $detailPath) {
                padDetailView
                    .navigationDestination(for: DetailPushRoute.self) { route in
                        switch route {
                        case .word(let id):
                            WordDetailView(
                                appState: appState,
                                entryIDOrLemma: id,
                                onOpenWord: { next in detailPath.append(.word(next)) },
                                onOpenInscription: { next in detailPath.append(.inscription(next)) },
                                onOpenDescendants: { next in detailPath.append(.descendants(next)) }
                            )
                        case .inscription(let id):
                            InscriptionDetailView(
                                appState: appState,
                                idOrSignum: id,
                                onOpenWord: { next in detailPath.append(.word(next)) }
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
            .background(WurdaColor.bgPage.ignoresSafeArea())
        }
        .navigationSplitViewStyle(.balanced)
        .background(WurdaColor.bgPage.ignoresSafeArea())
        .background(PadContainerBackground())
    }

    @ViewBuilder
    private var padDetailView: some View {
        switch effectivePadSelection {
        case .word(let id):
            WordDetailView(
                appState: appState,
                entryIDOrLemma: id,
                isSplitDetailRoot: true,
                onOpenWord: { next in detailPath.append(.word(next)) },
                onOpenInscription: { next in detailPath.append(.inscription(next)) },
                onOpenDescendants: { next in detailPath.append(.descendants(next)) }
            )
        case .compare(let ids):
            CompareView(appState: appState, initialWords: ids)
                .toolbar(.hidden, for: .navigationBar)
        case .draft(let draftID):
            DraftEditorView(appState: appState, draftID: draftID)
                .toolbar(.hidden, for: .navigationBar)
        case nil:
            VStack(spacing: WurdaSpace.s3) {
                if mode == .words {
                    Text("No saved words yet. Open any word and tap Save to keep it here.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .multilineTextAlignment(.center)
                } else {
                    Text("No drafts yet. Build a runic inscription from dictionary words or your own words.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .multilineTextAlignment(.center)
                    Button {
                        let created = appState.createDraft(name: "Untitled draft")
                        padSelection = .draft(created.id)
                        detailPath = []
                    } label: {
                        Text("New draft")
                            .font(WurdaTypography.bodySemibold)
                            .foregroundStyle(WurdaColor.onAccent)
                            .padding(.horizontal, WurdaSpace.s4)
                            .frame(minHeight: WurdaLayout.minTouchTarget)
                            .background(RoundedRectangle(cornerRadius: WurdaRadius.control).fill(WurdaColor.accent))
                    }
                    .buttonStyle(.plain)
                    .wurdaPointerHover()
                }
            }
            .padding(WurdaSpace.s6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(WurdaColor.bgPage)
        }
    }

    private func transitionSavedToCompact() {
        let extra = detailPath.map { route -> SavedCompactRoute in
            switch route {
            case .word(let id): return .word(id)
            case .inscription(let id): return .inscription(id)
            case .descendants(let desc): return .descendants(desc)
            }
        }
        switch padSelection {
        case .word(let id):
            compactPath = [.word(id)] + extra
        case .compare(let ids):
            compactPath = [.compare(ids)] + extra
        case .draft(let id):
            compactPath = [.draft(id)] + extra
        case nil:
            compactPath = extra
        }
    }

    private func transitionSavedToRegular() {
        guard let first = compactPath.first else {
            padSelection = nil
            detailPath = []
            return
        }
        let rest = compactPath.dropFirst().compactMap { route -> DetailPushRoute? in
            switch route {
            case .word(let id): return .word(id)
            case .inscription(let id): return .inscription(id)
            case .descendants(let desc): return .descendants(desc)
            case .compare, .draft: return nil
            }
        }
        switch first {
        case .word(let id):
            mode = .words
            padSelection = .word(id)
            detailPath = rest
        case .compare(let ids):
            mode = .words
            padSelection = .compare(ids)
            detailPath = rest
        case .draft(let id):
            mode = .drafts
            padSelection = .draft(id)
            detailPath = rest
        case .inscription, .descendants:
            detailPath = rest
        }
    }

    private var compactStackBody: some View {
        NavigationStack(path: $compactPath) {
            ScrollView {
                sidebarContent(isRegularSplit: false)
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
            .navigationDestination(for: SavedCompactRoute.self) { route in
                switch route {
                case .word(let id):
                    WordDetailView(appState: appState, entryIDOrLemma: id)
                case .inscription(let id):
                    InscriptionDetailView(appState: appState, idOrSignum: id)
                case .descendants(let desc):
                    DescendantsDetailView(
                        appState: appState,
                        entryID: desc.entryID,
                        lemma: desc.lemma,
                        gloss: desc.gloss,
                        attested: desc.attested
                    )
                case .compare(let ids):
                    CompareView(appState: appState, initialWords: ids)
                case .draft(let id):
                    DraftEditorView(appState: appState, draftID: id)
                }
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
        }
    }

    private func sidebarContent(isRegularSplit: Bool) -> some View {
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
                wordsSection(isRegularSplit: isRegularSplit)
            case .drafts:
                draftsSection(isRegularSplit: isRegularSplit)
            }
        }
    }

    @ViewBuilder
    private func wordsSection(isRegularSplit: Bool) -> some View {
        let lookup = entriesByID
        let activeSelection = isRegularSplit ? effectivePadSelection : nil

        if appState.savedWords.isEmpty {
            Text("No saved words yet. Open any word and tap Save to keep it here.")
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.textSecondary)
                .padding(.vertical, WurdaSpace.s2)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(appState.savedWords.enumerated()), id: \.element.entryId) { idx, record in
                    if let entry = lookup[record.entryId] {
                        let isSelected = activeSelection == .word(entry.id)
                        HStack(alignment: .center, spacing: WurdaSpace.s2) {
                            if isRegularSplit {
                                Button {
                                    padSelection = .word(entry.id)
                                    detailPath = []
                                } label: {
                                    ResultRow(
                                        lemma: AppFormatting.displayLemma(entry.lemma, attested: entry.attested),
                                        gloss: entry.gloss,
                                        partOfSpeech: AppFormatting.humanClassLine(pos: entry.pos, gender: nil, wordClass: entry.wordClass),
                                        status: AppFormatting.attestationStatus(attested: entry.attested)
                                    )
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .wurdaPointerHover()
                            } else {
                                Button {
                                    compactPath.append(.word(entry.id))
                                } label: {
                                    ResultRow(
                                        lemma: AppFormatting.displayLemma(entry.lemma, attested: entry.attested),
                                        gloss: entry.gloss,
                                        partOfSpeech: AppFormatting.humanClassLine(pos: entry.pos, gender: nil, wordClass: entry.wordClass),
                                        status: AppFormatting.attestationStatus(attested: entry.attested)
                                    )
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }

                            Button {
                                appState.removeSaved(record.entryId)
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(WurdaColor.textMuted)
                                    .frame(minWidth: WurdaLayout.minTouchTarget, minHeight: WurdaLayout.minTouchTarget)
                            }
                            .buttonStyle(.plain)
                            .wurdaPointerHover()
                            .accessibilityLabel("Remove \(entry.lemma)")
                        }
                        .padding(.horizontal, isRegularSplit ? WurdaSpace.s2 : 0)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                                    .fill(WurdaColor.bgHover)
                            }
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

                    if idx < appState.savedWords.count - 1 && !isRegularSplit {
                        Divider().overlay(WurdaColor.border)
                    }
                }
            }
        }

        Text(SavedWordsFooterCopy.text(isPhone: UIDevice.current.userInterfaceIdiom == .phone))
            .font(WurdaTypography.small)
            .foregroundStyle(WurdaColor.textSecondary)

        let validIDs = appState.savedWords.map(\.entryId).filter { lookup[$0] != nil }
        if validIDs.count >= 2 {
            if isRegularSplit {
                Button {
                    padSelection = .compare(Array(validIDs.prefix(8)))
                    detailPath = []
                } label: {
                    Text("Compare these words")
                        .font(WurdaTypography.bodySemibold)
                        .foregroundStyle(WurdaColor.accent)
                        .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                }
                .buttonStyle(.plain)
                .wurdaPointerHover()
            } else {
                Button {
                    compactPath.append(.compare(Array(validIDs.prefix(8))))
                } label: {
                    Text("Compare these words")
                        .font(WurdaTypography.bodySemibold)
                        .foregroundStyle(WurdaColor.accent)
                        .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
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
            .wurdaPointerHover()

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
            .wurdaPointerHover()
        }
    }

    @ViewBuilder
    private func draftsSection(isRegularSplit: Bool) -> some View {
        let activeSelection = isRegularSplit ? effectivePadSelection : nil

        Button {
            let created = appState.createDraft(name: "Untitled draft")
            if isRegularSplit {
                padSelection = .draft(created.id)
                detailPath = []
            } else {
                compactPath.append(.draft(created.id))
            }
        } label: {
            Text("New draft")
                .font(WurdaTypography.bodySemibold)
                .foregroundStyle(WurdaColor.onAccent)
                .padding(.horizontal, WurdaSpace.s4)
                .frame(minHeight: WurdaLayout.minTouchTarget)
                .background(RoundedRectangle(cornerRadius: WurdaRadius.control).fill(WurdaColor.accent))
        }
        .buttonStyle(.plain)
        .wurdaPointerHover()

        if appState.drafts.isEmpty {
            Text("No drafts yet. Build a runic inscription from dictionary words or your own words.")
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.textSecondary)
                .padding(.vertical, WurdaSpace.s2)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(appState.drafts.enumerated()), id: \.element.id) { idx, draft in
                    let isSelected = activeSelection == .draft(draft.id)
                    HStack {
                        if isRegularSplit {
                            Button {
                                padSelection = .draft(draft.id)
                                detailPath = []
                            } label: {
                                draftRowLabel(draft)
                            }
                            .buttonStyle(.plain)
                            .wurdaPointerHover()
                        } else {
                            Button {
                                compactPath.append(.draft(draft.id))
                            } label: {
                                draftRowLabel(draft)
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            appState.removeDraft(draft.id)
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(WurdaColor.textMuted)
                                .frame(minWidth: WurdaLayout.minTouchTarget, minHeight: WurdaLayout.minTouchTarget)
                        }
                        .buttonStyle(.plain)
                        .wurdaPointerHover()
                        .accessibilityLabel("Delete draft \(draft.name)")
                    }
                    .padding(.horizontal, isRegularSplit ? WurdaSpace.s2 : 0)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                                .fill(WurdaColor.bgHover)
                        }
                    }
                    if idx < appState.drafts.count - 1 && !isRegularSplit {
                        Divider().overlay(WurdaColor.border)
                    }
                }
            }
        }
    }

    private func draftRowLabel(_ draft: DraftRecord) -> some View {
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
            if let fileSize = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
               fileSize > ExportPayload.maxImportBytes {
                statusMessage = "This file is too large to import (limit is 1 MB). Nothing was changed."
                statusIsError = true
                return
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

import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct MacRunesView: View {
    public enum Mode: String, CaseIterable, Identifiable, Sendable {
        case write = "Write"
        case read = "Read"

        public var id: String { rawValue }
    }

    @Bindable var appState: AppState
    @Bindable var macModel: MacAppModel

    @State private var mode: Mode
    @State private var writeInput = "hurną"
    @State private var writeResult: WriteResult?
    @State private var attestations: [Attestation] = []
    @State private var writeError: String?
    @State private var writeTask: Task<Void, Never>?

    @State private var readInput = "ᚺᛁᛚᛞᛁᛉ"
    @State private var readResult: ReadResult?
    @State private var readError: String?
    @State private var readTask: Task<Void, Never>?

    public init(appState: AppState, macModel: MacAppModel, initialMode: Mode = .write) {
        self.appState = appState
        self.macModel = macModel
        self._mode = State(initialValue: initialMode)
    }

    private var trimmedWriteInput: String {
        writeInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedReadInput: String {
        readInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                    modeToggle

                    switch mode {
                    case .write:
                        writeContent(availableWidth: proxy.size.width - WurdaSpace.s6 * 2)
                    case .read:
                        readContent(availableWidth: proxy.size.width - WurdaSpace.s6 * 2)
                    }
                }
                .padding(.horizontal, WurdaSpace.s6)
                .padding(.vertical, WurdaSpace.s5)
                .frame(maxWidth: 980, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .background(WurdaColor.bgPage)
        .onAppear {
            macModel.activeToolbarTitle = "Runes"
            if mode == .write {
                runWrite(immediate: true)
            } else {
                runRead(immediate: true)
            }
        }
        .onChange(of: mode) { _, newMode in
            if newMode == .write {
                runWrite(immediate: true)
            } else {
                macModel.activeShareImagePayload = nil
                runRead(immediate: true)
            }
        }
        .onChange(of: writeInput) { _, _ in
            runWrite(immediate: false)
        }
        .onChange(of: readInput) { _, _ in
            runRead(immediate: false)
        }
        .onDisappear {
            writeTask?.cancel()
            readTask?.cancel()
        }
    }

    private var modeToggle: some View {
        HStack(spacing: 4) {
            ForEach(Mode.allCases) { item in
                let isSelected = mode == item
                Button {
                    mode = item
                } label: {
                    Text(item.rawValue)
                        .font(WurdaTypography.bodySemibold)
                        .foregroundStyle(isSelected ? WurdaColor.textPrimary : WurdaColor.textSecondary)
                        .padding(.horizontal, WurdaSpace.s4)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: WurdaRadius.control - 2, style: .continuous)
                                .fill(isSelected ? WurdaColor.bgCard : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("mac-runes-mode-\(item.rawValue.lowercased())")
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                .fill(WurdaColor.bgHover)
        )
    }

    public static func runeFontSize(for runes: String, panelInnerWidth: CGFloat) -> CGFloat {
        let trimmed = runes.trimmingCharacters(in: .whitespacesAndNewlines)
        let longestToken = max(1, trimmed.split(whereSeparator: \.isWhitespace).map(\.count).max() ?? trimmed.count)
        let totalCount = max(1, trimmed.count)
        let usableWidth = max(120, panelInnerWidth)
        let glyphAdvanceRatio: CGFloat = 0.72
        let wordFit = usableWidth / (CGFloat(longestToken) * glyphAdvanceRatio)
        let totalFit = (usableWidth * 1.85) / (CGFloat(totalCount) * glyphAdvanceRatio)
        return min(80, max(32, min(wordFit, totalFit)))
    }

    @ViewBuilder
    private func writeContent(availableWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
            TextField("\(AppConfig.current.languageName) word or name", text: $writeInput)
                .textFieldStyle(.plain)
                .font(WurdaTypography.lemmaList)
                .foregroundStyle(WurdaColor.textPrimary)
                .onSubmit {
                    runWrite(immediate: true)
                }
                .padding(.horizontal, WurdaSpace.s4)
                .frame(minHeight: 46)
                .background(
                    RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                        .fill(WurdaColor.bgCard)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                        .stroke(WurdaColor.textPrimary, lineWidth: 1.5)
                )
                .accessibilityLabel("\(AppConfig.current.languageName) word or name")
                .accessibilityIdentifier("mac-runes-write-input")

            Text("Type a \(AppConfig.current.languageName) word or name. English is not turned into runes.")
                .font(WurdaTypography.small)
                .foregroundStyle(WurdaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }

        if let writeError {
            Text(writeError)
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.accent)
                .wurdaSelectableText()
        } else if let result = writeResult {
            let panelWidth = min(max(availableWidth, 240), 980)
            MacLargeRunePanel(
                runes: result.text,
                transliteration: result.transliteration,
                scriptName: AppConfig.current.scriptName,
                status: AppFormatting.attestationStatus(for: result.label),
                fontSize: Self.runeFontSize(for: result.text, panelInnerWidth: panelWidth - WurdaSpace.s6 * 2)
            )

            let firstAtt = attestations.first
            if availableWidth >= 620, let firstAtt {
                HStack(alignment: .top, spacing: WurdaSpace.s4) {
                    whyRunesCard(result)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    onRealObjectCard(firstAtt)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
            } else {
                whyRunesCard(result)
                if let firstAtt {
                    onRealObjectCard(firstAtt)
                }
            }
        }
    }

    private func whyRunesCard(_ result: WriteResult) -> some View {
        SectionCard(title: "Why these runes") {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                let notes = AppFormatting.formatRuneNotes(from: result)
                ForEach(Array(notes.enumerated()), id: \.offset) { _, note in
                    Text(note)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .wurdaSelectableText()
                }

                if !result.warnings.isEmpty {
                    ForEach(Array(result.warnings.enumerated()), id: \.offset) { _, warning in
                        Text(warning.message)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.accent)
                            .fixedSize(horizontal: false, vertical: true)
                            .wurdaSelectableText()
                    }
                }

                Text(AppConfig.current.orthographyNote)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .wurdaSelectableText()
            }
        }
    }

    private func onRealObjectCard(_ first: Attestation) -> some View {
        Button {
            macModel.openInscriptionInCarved(first.inscriptionId)
        } label: {
            SectionCard(title: "On a real object") {
                VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                    let form = AppFormatting.cleanAttestationForm(first)
                    let label = first.kind == .compound ? "in \(form)" : form
                    Text("\(first.objectTypeEn ?? "Inscription") (\(first.signum)) spells this word \(label).")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .wurdaSelectableText()

                    if let runes = first.runes, !runes.isEmpty {
                        Text(runes)
                            .wurdaRunicFont(baseSize: WurdaFontMetrics.bodySize, relativeTo: .body)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .wurdaSelectableText()
                    }

                    Text(AppFormatting.rundataCredit)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .wurdaPointerHover()
    }

    @ViewBuilder
    private func readContent(availableWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
            TextField("Click runes below or paste runes", text: $readInput)
                .textFieldStyle(.plain)
                .wurdaRunicFont(baseSize: WurdaFontMetrics.headingSize, relativeTo: .title3)
                .foregroundStyle(WurdaColor.textPrimary)
                .onSubmit {
                    runRead(immediate: true)
                }
                .padding(.horizontal, WurdaSpace.s4)
                .frame(minHeight: 46)
                .background(
                    RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                        .fill(WurdaColor.bgCard)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                        .stroke(WurdaColor.textPrimary, lineWidth: 1.5)
                )
                .accessibilityLabel("\(AppConfig.current.scriptName) runes input")
                .accessibilityIdentifier("mac-runes-read-input")

            HStack(spacing: WurdaSpace.s2) {
                Button("Space") {
                    readInput += " "
                }
                .buttonStyle(.bordered)

                Button {
                    if !readInput.isEmpty { readInput.removeLast() }
                } label: {
                    Label("Delete", systemImage: "delete.left")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Delete last rune")

                Button("Clear") {
                    readInput = ""
                }
                .buttonStyle(.borderless)
                .foregroundStyle(WurdaColor.accent)
            }
        }

        if let readError {
            Text(readError)
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.accent)
        } else if let readResult {
            let panelWidth = min(max(availableWidth, 240), 980)
            MacLargeRunePanel(
                runes: trimmedReadInput,
                transliteration: readResult.transliteration,
                scriptName: AppConfig.current.scriptName,
                status: AppFormatting.attestationStatus(for: readResult.label),
                fontSize: Self.runeFontSize(for: trimmedReadInput, panelInnerWidth: panelWidth - WurdaSpace.s6 * 2)
            )

            let allCandidates = readResult.words.flatMap { word in
                word.candidates.map { (runes: word.runes, candidate: $0) }
            }
            SectionCard(title: "Possible words") {
                if allCandidates.isEmpty {
                    Text("No dictionary matches found for these runes.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(allCandidates.enumerated()), id: \.offset) { idx, item in
                            if let entryID = item.candidate.entryId {
                                Button {
                                    macModel.openWordInWords(entryID)
                                } label: {
                                    candidateRow(item.candidate, runes: item.runes)
                                }
                                .buttonStyle(.plain)
                                .wurdaPointerHover()
                            } else {
                                candidateRow(item.candidate, runes: item.runes)
                            }
                            if idx < allCandidates.count - 1 {
                                Divider().overlay(WurdaColor.border)
                            }
                        }
                    }
                }
            }
        }

        SectionCard(title: "\(AppConfig.current.scriptName) keyboard") {
            RuneKeyboardGrid(
                scriptName: AppConfig.current.scriptName,
                keys: WurdaSampleData.elderFutharkSampleKeys,
                columns: 8
            ) { key in
                readInput += key.rune
            }
        }
    }

    private func candidateRow(_ candidate: ReadCandidate, runes: String) -> some View {
        HStack(alignment: .top, spacing: WurdaSpace.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text(WurdaTypography.lemmaDisplayString(candidate.text))
                    .font(WurdaTypography.lemmaList)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .wurdaSelectableText()
                if let detail = candidate.detail, !detail.isEmpty {
                    Text(detail)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .wurdaSelectableText()
                }
                Text(runes)
                    .wurdaRunicFont(baseSize: WurdaFontMetrics.smallSize, relativeTo: .footnote)
                    .foregroundStyle(WurdaColor.textMuted)
                    .wurdaSelectableText()
            }
            Spacer(minLength: WurdaSpace.s2)
            LabelPill(AppFormatting.attestationStatus(for: candidate.label))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, WurdaSpace.s2)
        .contentShape(Rectangle())
    }

    private func runWrite(immediate: Bool) {
        writeTask?.cancel()
        let query = trimmedWriteInput
        guard !query.isEmpty else {
            writeResult = nil
            attestations = []
            writeError = nil
            macModel.activeToolRunes = nil
            macModel.activeShareImagePayload = nil
            return
        }
        guard let engine = appState.engine else { return }

        writeTask = Task {
            if !immediate {
                try? await Task.sleep(for: .milliseconds(100))
            }
            guard !Task.isCancelled else { return }
            do {
                let res = try await engine.write(WriteRequest(
                    textOrId: query,
                    pairing: "gem-pro.elder-futhark",
                    separator: .space,
                    direction: nil,
                    maxAlternatives: 3,
                    trace: true
                ))
                guard !Task.isCancelled else { return }
                writeResult = res
                writeError = nil
                macModel.activeToolRunes = res.text
                macModel.activeShareImagePayload = MacRuneSharePayload(
                    runes: res.text,
                    transliteration: res.transliteration,
                    labelKind: res.label.kind.rawValue,
                    scriptName: AppConfig.current.scriptName
                )

                let attRes = try? await engine.attestations(query)
                guard !Task.isCancelled else { return }
                attestations = attRes?.attestations ?? []
            } catch {
                guard !Task.isCancelled else { return }
                writeResult = nil
                attestations = []
                macModel.activeToolRunes = nil
                macModel.activeShareImagePayload = nil
                writeError = "Could not turn this text into \(AppConfig.current.scriptName) runes. Enter a \(AppConfig.current.languageName) word or name."
            }
        }
    }

    private func runRead(immediate: Bool) {
        readTask?.cancel()
        let query = trimmedReadInput
        guard !query.isEmpty else {
            readResult = nil
            readError = nil
            macModel.activeToolRunes = nil
            return
        }
        guard let engine = appState.engine else { return }

        macModel.activeToolRunes = query
        readTask = Task {
            if !immediate {
                try? await Task.sleep(for: .milliseconds(100))
            }
            guard !Task.isCancelled else { return }
            do {
                let res = try await engine.read(ReadRequest(
                    runes: query,
                    pairing: "gem-pro.elder-futhark",
                    maxCandidates: 10
                ))
                guard !Task.isCancelled else { return }
                readResult = res
                readError = nil
            } catch {
                guard !Task.isCancelled else { return }
                readResult = nil
                readError = "Could not read these runes."
            }
        }
    }
}

private struct MacLargeRunePanel: View {
    let runes: String
    let transliteration: String
    let scriptName: String
    let status: WurdaAttestationStatus
    let fontSize: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s3) {
            Text(runes)
                .font(.custom(WurdaFonts.notoSansRunic.postScriptName, size: fontSize))
                .foregroundStyle(WurdaColor.runePanelFg)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .wurdaSelectableText()
                .accessibilityLabel(Text("\(scriptName) runes: \(transliteration)"))

            Text(transliteration)
                .font(.custom(WurdaFonts.sourceSerifRegular.postScriptName, size: 20))
                .foregroundStyle(WurdaColor.runePanelMeta)
                .fixedSize(horizontal: false, vertical: true)
                .wurdaSelectableText()
                .accessibilityLabel(Text("Transliteration: \(transliteration)"))

            HStack(spacing: WurdaSpace.s2) {
                LabelPill(status)
                Text(scriptName)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.runePanelMeta)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, WurdaSpace.s6)
        .padding(.vertical, WurdaSpace.s5)
        .background(
            RoundedRectangle(cornerRadius: WurdaRadius.runePanel, style: .continuous)
                .fill(WurdaColor.runePanelBg)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("\(scriptName) rune panel, \(transliteration), \(status.displayName)"))
    }
}

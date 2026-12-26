import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct RunesReadView: View {
    @Bindable var appState: AppState

    @State private var runesInput = "ᚺᛁᛚᛞᛁᛉ"
    @State private var readResult: ReadResult?
    @State private var errorMessage: String?
    @State private var workTask: Task<Void, Never>?

    public init(appState: AppState) {
        self.appState = appState
    }

    private var trimmedRunes: String {
        runesInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s4) {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                TextField("Tap runes below", text: $runesInput)
                    .wurdaRunicFont(baseSize: WurdaFontMetrics.headingSize, relativeTo: .title3)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit {
                        KeyboardDismissal.dismiss()
                        runRead(immediate: true)
                    }
                    .padding(.horizontal, WurdaSpace.s3)
                    .frame(minHeight: WurdaLayout.minTouchTarget + 4)
                    .background(
                        RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                            .fill(WurdaColor.bgCard)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                            .stroke(WurdaColor.textPrimary, lineWidth: 1.5)
                    )
                    .accessibilityLabel("\(AppConfig.current.scriptName) runes input")

                HStack(spacing: WurdaSpace.s2) {
                    Button {
                        runesInput += " "
                    } label: {
                        Text("Space")
                            .font(WurdaTypography.small.weight(.semibold))
                            .foregroundStyle(WurdaColor.textPrimary)
                            .padding(.horizontal, WurdaSpace.s3)
                            .frame(minHeight: WurdaLayout.minTouchTarget)
                            .background(RoundedRectangle(cornerRadius: WurdaRadius.navPill).fill(WurdaColor.bgSurface))
                            .overlay(RoundedRectangle(cornerRadius: WurdaRadius.navPill).stroke(WurdaColor.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button {
                        if !runesInput.isEmpty { runesInput.removeLast() }
                    } label: {
                        Image(systemName: "delete.left")
                            .foregroundStyle(WurdaColor.textPrimary)
                            .frame(minWidth: WurdaLayout.minTouchTarget, minHeight: WurdaLayout.minTouchTarget)
                            .background(RoundedRectangle(cornerRadius: WurdaRadius.navPill).fill(WurdaColor.bgSurface))
                            .overlay(RoundedRectangle(cornerRadius: WurdaRadius.navPill).stroke(WurdaColor.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Delete last rune")

                    Button {
                        runesInput = ""
                    } label: {
                        Text("Clear")
                            .font(WurdaTypography.small.weight(.semibold))
                            .foregroundStyle(WurdaColor.accent)
                            .padding(.horizontal, WurdaSpace.s3)
                            .frame(minHeight: WurdaLayout.minTouchTarget)
                    }
                    .buttonStyle(.plain)
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.accent)
            } else if let readResult {
                RunePanel(
                    runes: trimmedRunes,
                    transliteration: readResult.transliteration,
                    scriptName: AppConfig.current.scriptName,
                    status: AppFormatting.attestationStatus(for: readResult.label)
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
                                    NavigationLink(value: WordRoute(idOrLemma: entryID)) {
                                        candidateRow(item.candidate, runes: item.runes)
                                    }
                                    .buttonStyle(.plain)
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

            SectionCard {
                RuneKeyboardGrid(
                    scriptName: AppConfig.current.scriptName,
                    keys: WurdaSampleData.elderFutharkSampleKeys,
                    columns: 6
                ) { key in
                    runesInput += key.rune
                }
            }
        }
        .onAppear { runRead() }
        .onChange(of: runesInput) { _, _ in runRead() }
    }

    private func candidateRow(_ candidate: ReadCandidate, runes: String) -> some View {
        HStack(alignment: .top, spacing: WurdaSpace.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text(WurdaTypography.lemmaDisplayString(candidate.text))
                    .font(WurdaTypography.lemmaList)
                    .foregroundStyle(WurdaColor.textPrimary)
                if let detail = candidate.detail, !detail.isEmpty {
                    Text(detail)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
                Text(runes)
                    .wurdaRunicFont(baseSize: WurdaFontMetrics.smallSize, relativeTo: .footnote)
                    .foregroundStyle(WurdaColor.textMuted)
            }
            Spacer(minLength: WurdaSpace.s2)
            LabelPill(AppFormatting.attestationStatus(for: candidate.label))
        }
        .frame(maxWidth: .infinity, minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
        .padding(.vertical, WurdaSpace.s2)
        .contentShape(Rectangle())
    }

    private func runRead(immediate: Bool = false) {
        workTask?.cancel()
        let query = trimmedRunes
        guard !query.isEmpty else {
            readResult = nil
            errorMessage = nil
            return
        }
        guard let engine = appState.engine else { return }

        workTask = Task {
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
                errorMessage = nil
            } catch {
                guard !Task.isCancelled else { return }
                readResult = nil
                errorMessage = "Could not read these runes."
            }
        }
    }
}

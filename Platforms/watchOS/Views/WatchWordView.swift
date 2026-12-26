import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

struct WatchWordView: View {
    @Bindable var appState: AppState
    let entryID: String

    @State private var detail: EntryDetail?
    @State private var isLoading = true
    @State private var loadError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                if isLoading {
                    ProgressView()
                        .tint(WatchPalette.accent)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, WurdaSpace.s4)
                } else if let loadError {
                    Text(loadError)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WatchPalette.accent)
                } else if let detail {
                    wordContent(detail)
                }
            }
            .padding(.horizontal, WurdaSpace.s2)
            .padding(.bottom, WurdaSpace.s4)
        }
        .background(Color.black)
        .navigationTitle(navTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: entryID) {
            await loadWord()
        }
    }

    private var navTitle: String {
        guard let detail else { return "Word" }
        return AppFormatting.displayLemma(detail.lemma, label: detail.label)
    }

    @ViewBuilder
    private func wordContent(_ detail: EntryDetail) -> some View {
        let lemmaText = AppFormatting.displayLemma(detail.lemma, label: detail.label)
        let primaryGloss = detail.senses.first?.glosses.map(\.text).joined(separator: "; ") ?? ""
        let status = AppFormatting.attestationStatus(for: detail.label)

        VStack(alignment: .leading, spacing: 3) {
            Text(WurdaTypography.lemmaDisplayString(lemmaText))
                .font(WurdaTypography.custom(
                    WurdaFonts.sourceSerifSemibold,
                    size: 22,
                    relativeTo: .title3
                ))
                .foregroundStyle(WatchPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if !primaryGloss.isEmpty {
                Text(primaryGloss)
                    .font(WurdaTypography.custom(WurdaFonts.interRegular, size: 15, relativeTo: .body))
                    .foregroundStyle(WatchPalette.textPrimary.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
            }

            WatchLabelPill(status)
                .padding(.top, 2)
        }

        if let attestations = detail.attestations, !attestations.isEmpty {
            Divider()
                .overlay(WatchPalette.border)
                .padding(.vertical, 2)

            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                Text("CARVED ON")
                    .font(WurdaTypography.custom(WurdaFonts.interSemiBold, size: 11, relativeTo: .caption2))
                    .tracking(0.6)
                    .foregroundStyle(WatchPalette.textSecondary)

                ForEach(Array(attestations.enumerated()), id: \.offset) { idx, att in
                    VStack(alignment: .leading, spacing: 2) {
                        if let runes = att.runes, !runes.isEmpty {
                            Text(runes)
                                .wurdaRunicFont(baseSize: 15, relativeTo: .body)
                                .foregroundStyle(WatchPalette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        let objectLabel = att.objectTypeEn ?? "Inscription"
                        let place = AppFormatting.formatCompactAttestationPlace(
                            signum: att.signum,
                            rawFindPlace: att.findPlace
                        )
                        let dating = AppFormatting.formatDatingEn(att.dating)
                        let detailsLine = [
                            "\(objectLabel) (\(att.signum))",
                            place,
                            dating.isEmpty ? nil : dating,
                        ].compactMap { $0 }.joined(separator: ", ")

                        Text(detailsLine)
                            .font(WurdaTypography.custom(WurdaFonts.interRegular, size: 12, relativeTo: .caption))
                            .foregroundStyle(WatchPalette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if idx < attestations.count - 1 {
                        Divider().overlay(WatchPalette.border.opacity(0.6))
                    }
                }
            }
        }

        VStack(spacing: 6) {
            if let runes = detail.runes, !runes.text.isEmpty {
                NavigationLink(
                    value: WatchRoute.runes(
                        WatchRunesData(
                            runes: runes.text,
                            transliteration: runes.transliteration,
                            status: AppFormatting.attestationStatus(for: runes.label)
                        )
                    )
                ) {
                    Label("Runes", systemImage: "character.textbox")
                        .font(WurdaTypography.bodySemibold)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(WatchPalette.bgCard)
                .foregroundStyle(WatchPalette.textPrimary)
                .accessibilityIdentifier("watch-word-runes-button")
            }

            let saved = appState.isSaved(detail.id)
            Button {
                appState.toggleSaved(detail.id)
            } label: {
                Label(saved ? "Saved" : "Save word", systemImage: saved ? "bookmark.fill" : "bookmark")
                    .font(WurdaTypography.bodySemibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(saved ? WatchPalette.accent : WatchPalette.textSecondary)
            .accessibilityIdentifier("watch-word-save-button")
        }
        .padding(.top, 4)

        Text("The full page is on the iPhone.")
            .font(WurdaTypography.custom(WurdaFonts.interRegular, size: 11, relativeTo: .caption2))
            .foregroundStyle(WatchPalette.textMuted)
            .padding(.top, 2)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func loadWord() async {
        isLoading = true
        loadError = nil
        guard let engine = appState.engine else {
            loadError = "Dictionary is not ready."
            isLoading = false
            return
        }
        do {
            let result = try await engine.entry(EntryRequest(
                idOrLemma: entryID,
                language: AppConfig.current.languageCode,
                withRunes: true
            ))
            switch result {
            case .found(let found):
                detail = found
            case .ambiguous(let list):
                if let first = list.first,
                   let resolved = try? await engine.entry(EntryRequest(
                       idOrLemma: first.id,
                       language: AppConfig.current.languageCode,
                       withRunes: true
                   )),
                   case .found(let found) = resolved {
                    detail = found
                } else {
                    loadError = "Could not open this word."
                }
            case .unknown:
                loadError = "Could not open this word."
            }
        } catch {
            loadError = "Could not open this word."
        }
        isLoading = false
    }
}

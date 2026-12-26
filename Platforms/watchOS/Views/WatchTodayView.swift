import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

struct WatchTodayView: View {
    @Bindable var appState: AppState
    @State private var wotdEntry: WordIndex.Entry?
    @State private var detail: EntryDetail?
    @State private var loadError = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s2 + 2) {
                if let entry = wotdEntry {
                    NavigationLink(value: WatchRoute.word(entry.id)) {
                        todayWordCard(entry: entry, detail: detail)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("watch-today-word-card")
                } else if loadError {
                    Text("Word of the day is unavailable.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WatchPalette.textSecondary)
                } else {
                    ProgressView()
                        .tint(WatchPalette.accent)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, WurdaSpace.s4)
                }

                Divider()
                    .overlay(WatchPalette.border)
                    .padding(.vertical, 2)

                NavigationLink(value: WatchRoute.search) {
                    watchActionRow(title: "Search", systemImage: "magnifyingglass", trailing: nil)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch-today-search-button")

                NavigationLink(value: WatchRoute.saved) {
                    let count = appState.savedWords.count
                    watchActionRow(
                        title: "Saved",
                        systemImage: "bookmark",
                        trailing: count > 0 ? "\(count)" : nil
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch-today-saved-button")

                NavigationLink(value: WatchRoute.about) {
                    watchActionRow(title: "About", systemImage: "info.circle", trailing: nil)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch-today-about-button")
            }
            .padding(.horizontal, WurdaSpace.s2)
            .padding(.bottom, WurdaSpace.s4)
        }
        .background(Color.black)
        .navigationTitle("Today")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadWordOfTheDay()
        }
    }

    @ViewBuilder
    private func todayWordCard(entry: WordIndex.Entry, detail: EntryDetail?) -> some View {
        let attested = detail.map { $0.label.kind == .attested } ?? entry.attested
        let lemmaText = AppFormatting.displayLemma(detail?.lemma ?? entry.lemma, attested: attested)
        let gloss = detail?.senses.first?.glosses.first?.text ?? entry.gloss
        let classLine = AppFormatting.humanClassLine(
            pos: detail?.pos ?? entry.pos,
            gender: detail?.gender,
            wordClass: detail?.class ?? entry.wordClass
        )
        let status = detail.map { AppFormatting.attestationStatus(for: $0.label) }
            ?? AppFormatting.attestationStatus(attested: attested)

        VStack(alignment: .leading, spacing: 3) {
            if let runes = detail?.runes?.text, !runes.isEmpty {
                Text(runes)
                    .wurdaRunicFont(baseSize: 19, relativeTo: .title3)
                    .foregroundStyle(WatchPalette.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Text(WurdaTypography.lemmaDisplayString(lemmaText))
                .font(WurdaTypography.custom(
                    WurdaFonts.sourceSerifSemibold,
                    size: 19,
                    relativeTo: .title3
                ))
                .foregroundStyle(WatchPalette.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.75)

            if !gloss.isEmpty {
                Text(gloss)
                    .font(WurdaTypography.custom(WurdaFonts.interRegular, size: 14, relativeTo: .footnote))
                    .foregroundStyle(WatchPalette.textPrimary.opacity(0.92))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }

            if !classLine.isEmpty {
                Text(classLine)
                    .font(WurdaTypography.custom(WurdaFonts.interRegular, size: 11, relativeTo: .caption2))
                    .foregroundStyle(WatchPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            WatchLabelPill(status)
                .padding(.top, 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(lemmaText), \(gloss), \(status.displayName). Open word.")
    }

    private func watchActionRow(title: String, systemImage: String, trailing: String?) -> some View {
        HStack(spacing: WurdaSpace.s2) {
            Image(systemName: systemImage)
                .font(.body)
                .foregroundStyle(WatchPalette.accent)
                .frame(width: 20)
            Text(title)
                .font(WurdaTypography.bodySemibold)
                .foregroundStyle(WatchPalette.textPrimary)
            Spacer(minLength: 4)
            if let trailing {
                Text(trailing)
                    .font(WurdaTypography.label)
                    .foregroundStyle(WatchPalette.textSecondary)
            }
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(WatchPalette.textMuted)
        }
        .padding(.horizontal, WurdaSpace.s3)
        .padding(.vertical, WurdaSpace.s2 + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(WatchPalette.bgCard)
        )
    }

    private func loadWordOfTheDay() async {
        guard let index = appState.wordIndex else {
            loadError = true
            return
        }
        guard let picked = FeaturedContent.pickWordOfTheDay(from: index) else {
            loadError = true
            return
        }
        wotdEntry = picked
        guard let engine = appState.engine else { return }
        if let result = try? await engine.entry(EntryRequest(
            idOrLemma: picked.id,
            language: AppConfig.current.languageCode,
            withRunes: true
        )), case .found(let found) = result {
            detail = found
        }
    }
}

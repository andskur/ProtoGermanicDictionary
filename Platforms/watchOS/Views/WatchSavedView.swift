import SwiftUI
import WurdaDesign
import WurdaDesignUI

struct WatchSavedView: View {
    @Bindable var appState: AppState

    private var entriesByID: [String: WordIndex.Entry] {
        guard let entries = appState.wordIndex?.entries else { return [:] }
        return Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
    }

    var body: some View {
        let lookup = entriesByID
        Group {
            if appState.savedWords.isEmpty {
                ScrollView {
                    VStack(spacing: WurdaSpace.s2) {
                        Image(systemName: "bookmark")
                            .font(.title3)
                            .foregroundStyle(WatchPalette.textMuted)
                        Text("No saved words yet.")
                            .font(WurdaTypography.body)
                            .foregroundStyle(WatchPalette.textPrimary)
                            .multilineTextAlignment(.center)
                        Text("Words saved on your iPhone or here appear in this list.")
                            .font(WurdaTypography.label)
                            .foregroundStyle(WatchPalette.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, WurdaSpace.s2)
                    .padding(.top, WurdaSpace.s4)
                }
            } else {
                List {
                    ForEach(appState.savedWords) { record in
                        let entry = lookup[record.entryId]
                        let lemma = entry.map { AppFormatting.displayLemma($0.lemma, attested: $0.attested) } ?? record.entryId
                        let gloss = entry?.gloss ?? ""
                        let status = AppFormatting.attestationStatus(attested: entry?.attested ?? false)

                        NavigationLink(value: WatchRoute.word(record.entryId)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(WurdaTypography.lemmaDisplayString(lemma))
                                    .font(WurdaTypography.custom(
                                        WurdaFonts.sourceSerifSemibold,
                                        size: 16,
                                        relativeTo: .body
                                    ))
                                    .foregroundStyle(WatchPalette.textPrimary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)

                                if !gloss.isEmpty {
                                    Text(gloss)
                                        .font(WurdaTypography.custom(WurdaFonts.interRegular, size: 12, relativeTo: .caption))
                                        .foregroundStyle(WatchPalette.textSecondary)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                }
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("\(lemma), \(gloss), \(status.displayName)")
                        }
                        .listRowBackground(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(WatchPalette.bgCard)
                        )
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                appState.removeSaved(record.entryId)
                            } label: {
                                Label("Remove", systemImage: "trash")
                            }
                        }
                    }
                }
                .listStyle(.carousel)
            }
        }
        .background(Color.black)
        .navigationTitle("Saved")
        .navigationBarTitleDisplayMode(.inline)
    }
}

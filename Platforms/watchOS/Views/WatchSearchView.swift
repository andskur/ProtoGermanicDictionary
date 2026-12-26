import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

struct WatchSearchView: View {
    @Bindable var appState: AppState
    @State private var query: String = ""
    @State private var hits: [SearchHit] = []
    @State private var isSearching = false
    @State private var searchError: String?
    @State private var searchTask: Task<Void, Never>?

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                HStack(spacing: 6) {
                    TextField("Speak or type a word", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit {
                            triggerSearch(immediate: true)
                        }
                        .accessibilityIdentifier("watch-search-field")

                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(WatchPalette.textSecondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clear search")
                    }
                }

                if trimmedQuery.isEmpty {
                    Text("Speak or type an English or \(AppConfig.current.languageName) word.")
                        .font(WurdaTypography.label)
                        .foregroundStyle(WatchPalette.textSecondary)
                        .padding(.top, 4)
                } else if isSearching && hits.isEmpty {
                    ProgressView()
                        .tint(WatchPalette.accent)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, WurdaSpace.s3)
                } else if let searchError {
                    Text(searchError)
                        .font(WurdaTypography.label)
                        .foregroundStyle(WatchPalette.accent)
                } else if hits.isEmpty {
                    Text("No matches for \u{201C}\(trimmedQuery)\u{201D}.")
                        .font(WurdaTypography.label)
                        .foregroundStyle(WatchPalette.textSecondary)
                        .padding(.top, 4)
                } else {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(hits, id: \.entryId) { hit in
                            NavigationLink(value: WatchRoute.word(hit.entryId)) {
                                WatchWordRowCard(
                                    lemma: AppFormatting.displayLemma(hit.lemma, label: hit.label),
                                    gloss: hit.glossPreview,
                                    status: AppFormatting.attestationStatus(for: hit.label)
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("watch-search-hit-\(hit.entryId)")
                        }
                    }
                }
            }
            .padding(.horizontal, WurdaSpace.s1)
            .padding(.bottom, WurdaSpace.s4)
        }
        .background(Color.black)
        .navigationTitle(trimmedQuery.isEmpty ? "Search" : trimmedQuery)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: query) { _, _ in
            triggerSearch(immediate: false)
        }
        .onDisappear {
            searchTask?.cancel()
        }
    }

    private func triggerSearch(immediate: Bool) {
        searchTask?.cancel()
        let current = trimmedQuery
        guard !current.isEmpty else {
            hits = []
            searchError = nil
            isSearching = false
            return
        }
        guard let engine = appState.engine else { return }

        isSearching = true
        searchError = nil
        searchTask = Task {
            if !immediate {
                try? await Task.sleep(for: .milliseconds(150))
            }
            guard !Task.isCancelled else { return }
            do {
                let result = try await engine.search(SearchRequest(
                    query: current,
                    language: AppConfig.current.languageCode,
                    mode: .auto,
                    limit: 25,
                    typos: true,
                    attestedOnly: false
                ))
                guard !Task.isCancelled else { return }
                hits = result.hits
                isSearching = false
            } catch {
                guard !Task.isCancelled else { return }
                searchError = "Could not search right now."
                isSearching = false
            }
        }
    }
}

struct WatchWordRowCard: View {
    let lemma: String
    let gloss: String
    let status: WurdaAttestationStatus

    var body: some View {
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
        .padding(.horizontal, WurdaSpace.s3)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(WatchPalette.bgCard)
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(lemma), \(gloss), \(status.displayName)")
    }
}

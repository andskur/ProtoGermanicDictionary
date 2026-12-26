import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct InscriptionsListView: View {
    @Bindable var appState: AppState
    let metadata: LoadedPackMetadata

    @State private var allInscriptions: [InscriptionSummary] = []
    @State private var query = ""
    @State private var isLoading = true
    @State private var loadError: String?

    public init(appState: AppState, metadata: LoadedPackMetadata) {
        self.appState = appState
        self.metadata = metadata
    }

    private var filteredInscriptions: [InscriptionSummary] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return allInscriptions }
        return allInscriptions.filter { item in
            if item.signum.lowercased().contains(trimmed) { return true }
            if item.transliteration.lowercased().contains(trimmed) { return true }
            if AppFormatting.cleanRundataText(item.transliteration).lowercased().contains(trimmed) { return true }
            if let obj = item.objectTypeEn?.lowercased(), obj.contains(trimmed) { return true }
            if let place = item.findPlace.place?.lowercased(), place.contains(trimmed) { return true }
            if let parish = item.findPlace.parish?.lowercased(), parish.contains(trimmed) { return true }
            if let district = item.findPlace.district?.lowercased(), district.contains(trimmed) { return true }
            if let country = item.findPlace.country, AppFormatting.countryName(country).lowercased().contains(trimmed) {
                return true
            }
            if let runes = item.runes, runes.contains(trimmed) { return true }
            return false
        }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                SearchField(
                    text: $query,
                    prompt: "Search signum, place, object or runes",
                    onSubmit: {
                        KeyboardDismissal.dismiss()
                    }
                )
                .submitLabel(.search)

                Text("\(AppFormatting.formatCount(filteredInscriptions.count)) of \(AppFormatting.formatCount(allInscriptions.isEmpty ? metadata.inscriptionCount : allInscriptions.count)) inscriptions")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)

                if isLoading {
                    ProgressView("Loading inscriptions...")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, WurdaSpace.s6)
                } else if let loadError {
                    Text(loadError)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.accent)
                } else if filteredInscriptions.isEmpty {
                    Text("No inscriptions matched \u{201C}\(query.trimmingCharacters(in: .whitespacesAndNewlines))\u{201D}.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .padding(.vertical, WurdaSpace.s4)
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(filteredInscriptions.enumerated()), id: \.element.id) { idx, item in
                            NavigationLink(value: InscriptionRoute(idOrSignum: item.id)) {
                                inscriptionRow(item)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if idx < filteredInscriptions.count - 1 {
                                Divider().overlay(WurdaColor.border)
                            }
                        }
                    }
                }

                Text(AppFormatting.rundataCredit)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, WurdaSpace.s2)
            }
            .padding(.horizontal, WurdaSpace.s4)
            .padding(.vertical, WurdaSpace.s3)
            .frame(maxWidth: 700, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(WurdaColor.bgPage.ignoresSafeArea())
        .scrollDismissesKeyboard(.immediately)
        .dismissKeyboardOnBackgroundTap()
        .navigationTitle("Inscriptions")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadInscriptions()
        }
        .onDisappear {
            KeyboardDismissal.dismiss()
        }
    }

    private func inscriptionRow(_ item: InscriptionSummary) -> some View {
        let title = item.findPlace.place.flatMap { place in
            if let obj = item.objectTypeEn {
                return "\(place) \(obj)"
            }
            return place
        } ?? item.objectTypeEn ?? item.signum
        let place = AppFormatting.formatSummaryFindPlace(signum: item.signum, findPlace: item.findPlace)
        let dating = AppFormatting.formatDatingEn(item.dating.text)
        let meta = [item.signum, place.isEmpty ? nil : place, dating.isEmpty ? nil : dating]
            .compactMap { $0 }
            .joined(separator: " \u{00B7} ")

        return VStack(alignment: .leading, spacing: WurdaSpace.s1) {
            HStack(alignment: .firstTextBaseline, spacing: WurdaSpace.s2) {
                Text(title)
                    .font(WurdaTypography.bodySemibold)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: WurdaSpace.s2)
                LabelPill(.attested)
            }

            if let runes = item.runes, !runes.isEmpty {
                Text(runes)
                    .wurdaRunicFont(baseSize: WurdaFontMetrics.bodySize, relativeTo: .body)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .lineLimit(2)
            } else if !item.transliteration.isEmpty {
                Text(AppFormatting.cleanRundataText(item.transliteration))
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .lineLimit(2)
            }

            Text(meta)
                .font(WurdaTypography.small)
                .foregroundStyle(WurdaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
        .padding(.vertical, WurdaSpace.s3)
    }

    private func loadInscriptions() async {
        isLoading = true
        loadError = nil
        guard let engine = appState.engine else {
            loadError = "Dictionary engine is unavailable."
            isLoading = false
            return
        }
        do {
            let result = try await engine.inscriptions()
            allInscriptions = result.inscriptions
        } catch {
            loadError = "Could not load inscriptions."
        }
        isLoading = false
    }
}

import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct MoreTabView: View {
    @Bindable var appState: AppState
    let metadata: LoadedPackMetadata

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var wotdDetail: EntryDetail?
    @State private var wotdInscriptionLine: String?
    @State private var carvedEntries: [(id: String, lemma: String, gloss: String)] = []
    @State private var didLoadFeatured = false

    public init(appState: AppState, metadata: LoadedPackMetadata) {
        self.appState = appState
        self.metadata = metadata
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                    Text("More")
                        .font(WurdaTypography.title)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)

                    featuredContent

                    VStack(spacing: 0) {
                        NavigationLink(value: MoreRoute.inscriptions) {
                            menuRow(
                                title: "Inscriptions",
                                subtitle: "\(AppFormatting.formatCount(metadata.inscriptionCount)) inscriptions in the released data"
                            )
                        }
                        .buttonStyle(.plain)

                        Divider().overlay(WurdaColor.border)

                        NavigationLink(value: MoreRoute.labels) {
                            menuRow(
                                title: "How to read the labels",
                                subtitle: "Attested, reconstructed, and what the asterisk means"
                            )
                        }
                        .buttonStyle(.plain)

                        Divider().overlay(WurdaColor.border)

                        NavigationLink(value: MoreRoute.licences) {
                            menuRow(
                                title: "Data and licences",
                                subtitle: "Wiktionary (CC BY-SA 4.0) and Rundata (ODbL)"
                            )
                        }
                        .buttonStyle(.plain)

                        Divider().overlay(WurdaColor.border)

                        Link(destination: IssueReportURL.releasesURL) {
                            menuRow(
                                title: "Get the data files",
                                subtitle: "Free download, the same files this app uses"
                            )
                        }
                        .buttonStyle(.plain)

                        Divider().overlay(WurdaColor.border)

                        Link(destination: IssueReportURL.build()) {
                            menuRow(
                                title: "Report a mistake",
                                subtitle: "Opens a form with the word filled in"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, WurdaSpace.s4)
                    .background(
                        RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                            .fill(WurdaColor.bgCard)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                            .stroke(WurdaColor.border, lineWidth: 1)
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Proto-Germanic Dictionary")
                        Text("Lexicon \(metadata.lexiconVersion) \u{00B7} Inscriptions \(metadata.inscriptionsVersion)")
                        Text("Everything works offline. No tracking.")
                    }
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, WurdaSpace.s1)
                }
                .padding(.horizontal, WurdaSpace.s4)
                .padding(.top, WurdaSpace.s3)
                .padding(.bottom, WurdaSpace.s6)
                .frame(maxWidth: 700, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: MoreRoute.self) { route in
                switch route {
                case .inscriptions:
                    InscriptionsListView(appState: appState, metadata: metadata)
                case .labels:
                    LabelsGuideView()
                case .licences:
                    DataLicencesView(metadata: metadata)
                }
            }
            .navigationDestination(for: InscriptionRoute.self) { route in
                InscriptionDetailView(appState: appState, idOrSignum: route.idOrSignum)
            }
            .navigationDestination(for: WordRoute.self) { route in
                WordDetailView(appState: appState, entryIDOrLemma: route.idOrLemma)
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
            .task {
                await loadFeaturedIfNeeded()
            }
        }
    }

    @ViewBuilder
    private var featuredContent: some View {
        if let wotd = wotdDetail {
            NavigationLink(value: WordRoute(idOrLemma: wotd.id)) {
                wordOfTheDayCard(wotd)
            }
            .buttonStyle(.plain)
        } else if let wotdIndex = appState.wordIndex.flatMap({ FeaturedContent.pickWordOfTheDay(from: $0) }) {
            NavigationLink(value: WordRoute(idOrLemma: wotdIndex.id)) {
                SectionCard(title: "Word of the day") {
                    HStack(alignment: .firstTextBaseline) {
                        Text(WurdaTypography.lemmaDisplayString(AppFormatting.displayLemma(wotdIndex.lemma, attested: wotdIndex.attested)))
                            .font(WurdaTypography.lemmaList)
                            .foregroundStyle(WurdaColor.textPrimary)
                        Spacer()
                        LabelPill(AppFormatting.attestationStatus(attested: wotdIndex.attested))
                    }
                    Text(wotdIndex.gloss)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                }
            }
            .buttonStyle(.plain)
        }

        if !carvedEntries.isEmpty {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                Text("Carved in runes")
                    .wurdaSectionHeadingStyle()
                    .accessibilityAddTraits(.isHeader)

                VStack(spacing: 0) {
                    ForEach(Array(carvedEntries.enumerated()), id: \.element.id) { idx, item in
                        NavigationLink(value: WordRoute(idOrLemma: item.id)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(WurdaTypography.lemmaDisplayString(item.lemma))
                                    .font(WurdaTypography.lemmaList)
                                    .foregroundStyle(WurdaColor.textPrimary)
                                Text(item.gloss)
                                    .font(WurdaTypography.body)
                                    .foregroundStyle(WurdaColor.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                            .padding(.vertical, WurdaSpace.s2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if idx < carvedEntries.count - 1 {
                            Divider().overlay(WurdaColor.border)
                        }
                    }
                }
            }
        }
    }

    private func wordOfTheDayCard(_ detail: EntryDetail) -> some View {
        let firstGloss = detail.senses.first?.glosses.first?.text ?? ""
        return SectionCard(title: "Word of the day") {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                    LabelPill(AppFormatting.attestationStatus(for: detail.label))
                    Text(WurdaTypography.lemmaDisplayString(AppFormatting.displayLemma(detail.lemma, label: detail.label)))
                        .font(WurdaTypography.headwordCompact)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: WurdaSpace.s2) {
                    Text(WurdaTypography.lemmaDisplayString(AppFormatting.displayLemma(detail.lemma, label: detail.label)))
                        .font(WurdaTypography.headwordCompact)
                        .foregroundStyle(WurdaColor.textPrimary)
                    Spacer(minLength: WurdaSpace.s2)
                    LabelPill(AppFormatting.attestationStatus(for: detail.label))
                }
            }

            if !firstGloss.isEmpty {
                Text(firstGloss)
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textPrimary)
            }

            if let runes = detail.runes, !runes.text.isEmpty {
                Text(runes.text)
                    .wurdaRunicFont(baseSize: WurdaFontMetrics.headingSize, relativeTo: .title3)
                    .foregroundStyle(WurdaColor.textPrimary)
            }

            if let line = wotdInscriptionLine, !line.isEmpty {
                Text(line)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func loadFeaturedIfNeeded() async {
        guard !didLoadFeatured else { return }
        didLoadFeatured = true
        guard let engine = appState.engine, let index = appState.wordIndex else { return }

        if let wotd = FeaturedContent.pickWordOfTheDay(from: index) {
            if let result = try? await engine.entry(EntryRequest(idOrLemma: wotd.id, language: "gem-pro", withRunes: true)),
               case .found(let detail) = result {
                wotdDetail = detail
                if let att = detail.attestations?.first {
                    let objectLabel = att.objectTypeEn ?? "inscription"
                    let place = AppFormatting.formatCompactAttestationPlace(signum: att.signum, rawFindPlace: att.findPlace)
                    let dating = AppFormatting.formatDatingEn(att.dating)
                    var parts = ["Carved on \(objectLabel) (\(att.signum))"]
                    if let place, !place.isEmpty { parts.append(place) }
                    if !dating.isEmpty { parts.append(dating) }
                    wotdInscriptionLine = parts.joined(separator: ", ")
                }
            }
        }

        let byID = Dictionary(uniqueKeysWithValues: index.entries.map { ($0.id, $0) })
        let items = FeaturedContent.carvedInRunes
            .filter { $0.entryId != wotdDetail?.id }
            .prefix(3)
            .compactMap { item -> (id: String, lemma: String, gloss: String)? in
                guard let entry = byID[item.entryId] else { return nil }
                return (
                    id: entry.id,
                    lemma: AppFormatting.displayLemma(entry.lemma, attested: entry.attested),
                    gloss: entry.gloss
                )
            }
        carvedEntries = items
    }

    private func menuRow(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s1) {
            Text(title)
                .font(WurdaTypography.heading)
                .foregroundStyle(WurdaColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(WurdaTypography.small)
                .foregroundStyle(WurdaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
        .padding(.vertical, WurdaSpace.s4)
        .contentShape(Rectangle())
    }
}

public enum MoreRoute: Hashable, Sendable {
    case inscriptions
    case labels
    case licences
}

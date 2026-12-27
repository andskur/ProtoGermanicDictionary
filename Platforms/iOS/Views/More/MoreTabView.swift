import SwiftUI
import UIKit
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct MoreTabView: View {
    @Bindable var appState: AppState
    let metadata: LoadedPackMetadata

    private enum PadDetailSelection: Equatable, Sendable {
        case word(String)
        case inscription(String)
        case labels
        case licences
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var wotdDetail: EntryDetail?
    @State private var wotdInscriptionLine: String?
    @State private var carvedEntries: [(id: String, lemma: String, gloss: String)] = []
    @State private var didLoadFeatured = false

    private enum MoreCompactRoute: Hashable, Sendable {
        case inscriptions
        case labels
        case licences
        case word(String)
        case inscription(String)
        case descendants(DescendantsRoute)
    }

    @State private var padShowingInscriptions = false
    @State private var padSelection: PadDetailSelection?
    @State private var detailPath: [DetailPushRoute] = []
    @State private var compactPath: [MoreCompactRoute] = []

    public init(appState: AppState, metadata: LoadedPackMetadata) {
        self.appState = appState
        self.metadata = metadata
    }

    private var isRegularPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad && horizontalSizeClass == .regular
    }

    private var defaultWordID: String? {
        wotdDetail?.id ?? appState.wordIndex.flatMap { FeaturedContent.pickWordOfTheDay(from: $0)?.id ?? $0.entries.first?.id }
    }

    private var effectivePadSelection: PadDetailSelection? {
        if let padSelection {
            return padSelection
        }
        return defaultWordID.map { .word($0) }
    }

    public var body: some View {
        Group {
            if isRegularPad {
                regularSplitBody
            } else {
                compactStackBody
            }
        }
        .task {
            await loadFeaturedIfNeeded()
        }
        .onChange(of: isRegularPad) { wasRegular, nowRegular in
            guard wasRegular != nowRegular else { return }
            if nowRegular {
                transitionMoreToRegular()
            } else {
                transitionMoreToCompact()
            }
        }
    }

    private func transitionMoreToCompact() {
        let extra = detailPath.map { route -> MoreCompactRoute in
            switch route {
            case .word(let id): return .word(id)
            case .inscription(let id): return .inscription(id)
            case .descendants(let desc): return .descendants(desc)
            }
        }
        if padShowingInscriptions {
            if case .inscription(let id) = padSelection {
                compactPath = [.inscriptions, .inscription(id)] + extra
            } else {
                compactPath = [.inscriptions] + extra
            }
            return
        }
        switch padSelection {
        case .word(let id):
            compactPath = [.word(id)] + extra
        case .inscription(let id):
            compactPath = [.inscription(id)] + extra
        case .labels:
            compactPath = [.labels] + extra
        case .licences:
            compactPath = [.licences] + extra
        case nil:
            compactPath = extra
        }
    }

    private func transitionMoreToRegular() {
        guard let first = compactPath.first else {
            padShowingInscriptions = false
            padSelection = nil
            detailPath = []
            return
        }
        let rest = compactPath.dropFirst().compactMap { route -> DetailPushRoute? in
            switch route {
            case .word(let id): return .word(id)
            case .inscription(let id): return .inscription(id)
            case .descendants(let desc): return .descendants(desc)
            case .inscriptions, .labels, .licences: return nil
            }
        }
        switch first {
        case .inscriptions:
            padShowingInscriptions = true
            if case .inscription(let id) = rest.first {
                padSelection = .inscription(id)
                detailPath = Array(rest.dropFirst())
            } else {
                padSelection = nil
                detailPath = rest
            }
        case .labels:
            padShowingInscriptions = false
            padSelection = .labels
            detailPath = rest
        case .licences:
            padShowingInscriptions = false
            padSelection = .licences
            detailPath = rest
        case .word(let id):
            padShowingInscriptions = false
            padSelection = .word(id)
            detailPath = rest
        case .inscription(let id):
            padShowingInscriptions = true
            padSelection = .inscription(id)
            detailPath = rest
        case .descendants:
            padShowingInscriptions = false
            detailPath = rest
        }
    }

    private var regularSplitBody: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            Group {
                if padShowingInscriptions {
                    VStack(spacing: 0) {
                        HStack(spacing: WurdaSpace.s2) {
                            Button {
                                padShowingInscriptions = false
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "chevron.left")
                                    Text("More")
                                }
                                .font(WurdaTypography.bodySemibold)
                                .foregroundStyle(WurdaColor.accent)
                                .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                            .wurdaPointerHover()
                            .accessibilityIdentifier("inscriptions-back-to-more")

                            Spacer()

                            Text("Inscriptions")
                                .font(WurdaTypography.bodySemibold)
                                .foregroundStyle(WurdaColor.textPrimary)

                            Spacer()
                        }
                        .padding(.horizontal, WurdaSpace.s3)
                        .background(WurdaColor.bgPage)
                        .overlay(alignment: .bottom) {
                            Divider().overlay(WurdaColor.border)
                        }

                        InscriptionsListView(
                            appState: appState,
                            metadata: metadata,
                            selectedInscriptionID: {
                                if case .inscription(let id) = effectivePadSelection { return id }
                                return nil
                            }(),
                            isSidebarEmbedded: true,
                            onSelectInscription: { id in
                                padSelection = .inscription(id)
                                detailPath = []
                            },
                            onDefaultInscription: { firstID in
                                if case .inscription = padSelection {
                                    return
                                }
                                padSelection = .inscription(firstID)
                            }
                        )
                    }
                    .background(WurdaColor.bgPage.ignoresSafeArea())
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                            Text("More")
                                .font(WurdaTypography.title)
                                .foregroundStyle(WurdaColor.textPrimary)
                                .accessibilityAddTraits(.isHeader)

                            featuredContent(isRegularSplit: true)
                            menuCard(isRegularSplit: true)
                            footerBlock
                        }
                        .padding(.horizontal, WurdaSpace.s4)
                        .padding(.top, WurdaSpace.s3)
                        .padding(.bottom, WurdaSpace.s6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .background(WurdaColor.bgPage.ignoresSafeArea())
                }
            }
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
        case .inscription(let id):
            InscriptionDetailView(
                appState: appState,
                idOrSignum: id,
                isSplitDetailRoot: true,
                onOpenWord: { next in detailPath.append(.word(next)) }
            )
        case .labels:
            LabelsGuideView(isSplitDetailRoot: true)
        case .licences:
            DataLicencesView(metadata: metadata, isSplitDetailRoot: true)
        case nil:
            ProgressView("Opening dictionary...")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(WurdaColor.bgPage.ignoresSafeArea())
                .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var compactStackBody: some View {
        NavigationStack(path: $compactPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                    Text("More")
                        .font(WurdaTypography.title)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)

                    featuredContent(isRegularSplit: false)
                    menuCard(isRegularSplit: false)
                    footerBlock
                }
                .padding(.horizontal, WurdaSpace.s4)
                .padding(.top, WurdaSpace.s3)
                .padding(.bottom, WurdaSpace.s6)
                .frame(maxWidth: 700, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: MoreCompactRoute.self) { route in
                switch route {
                case .inscriptions:
                    InscriptionsListView(
                        appState: appState,
                        metadata: metadata,
                        onSelectInscription: { id in
                            compactPath.append(.inscription(id))
                        }
                    )
                case .labels:
                    LabelsGuideView()
                case .licences:
                    DataLicencesView(metadata: metadata)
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
                }
            }
            .navigationDestination(for: MoreRoute.self) { route in
                switch route {
                case .inscriptions:
                    InscriptionsListView(
                        appState: appState,
                        metadata: metadata,
                        onSelectInscription: { id in
                            compactPath.append(.inscription(id))
                        }
                    )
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
        }
    }

    private func menuCard(isRegularSplit: Bool) -> some View {
        VStack(spacing: 0) {
            if isRegularSplit {
                Button {
                    padShowingInscriptions = true
                    detailPath = []
                } label: {
                    menuRow(
                        title: "Inscriptions",
                        subtitle: "\(AppFormatting.formatCount(metadata.inscriptionCount)) inscriptions in the released data"
                    )
                }
                .buttonStyle(.plain)
                .wurdaPointerHover()
            } else {
                Button {
                    compactPath.append(.inscriptions)
                } label: {
                    menuRow(
                        title: "Inscriptions",
                        subtitle: "\(AppFormatting.formatCount(metadata.inscriptionCount)) inscriptions in the released data"
                    )
                }
                .buttonStyle(.plain)
            }

            Divider().overlay(WurdaColor.border)

            if isRegularSplit {
                Button {
                    padSelection = .labels
                    detailPath = []
                } label: {
                    menuRow(
                        title: "How to read the labels",
                        subtitle: "Attested, reconstructed, and what the asterisk means"
                    )
                }
                .buttonStyle(.plain)
                .wurdaPointerHover()
            } else {
                Button {
                    compactPath.append(.labels)
                } label: {
                    menuRow(
                        title: "How to read the labels",
                        subtitle: "Attested, reconstructed, and what the asterisk means"
                    )
                }
                .buttonStyle(.plain)
            }

            Divider().overlay(WurdaColor.border)

            if isRegularSplit {
                Button {
                    padSelection = .licences
                    detailPath = []
                } label: {
                    menuRow(
                        title: "Data and licences",
                        subtitle: AppConfig.current.licencesSubtitle
                    )
                }
                .buttonStyle(.plain)
                .wurdaPointerHover()
            } else {
                Button {
                    compactPath.append(.licences)
                } label: {
                    menuRow(
                        title: "Data and licences",
                        subtitle: AppConfig.current.licencesSubtitle
                    )
                }
                .buttonStyle(.plain)
            }

            Divider().overlay(WurdaColor.border)

            Link(destination: IssueReportURL.releasesURL) {
                menuRow(
                    title: "Get the data files",
                    subtitle: "Free download, the same files this app uses"
                )
            }
            .buttonStyle(.plain)
            .wurdaPointerHover()

            Divider().overlay(WurdaColor.border)

            Link(destination: IssueReportURL.build()) {
                menuRow(
                    title: "Report a mistake",
                    subtitle: "Opens a form with the word filled in"
                )
            }
            .buttonStyle(.plain)
            .wurdaPointerHover()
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
    }

    private var footerBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(AppConfig.current.appDisplayName)
            Text("Lexicon \(metadata.lexiconVersion) \u{00B7} Inscriptions \(metadata.inscriptionsVersion)")
            Text("Everything works offline. No tracking.")
        }
        .font(WurdaTypography.small)
        .foregroundStyle(WurdaColor.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, WurdaSpace.s1)
    }

    @ViewBuilder
    private func featuredContent(isRegularSplit: Bool) -> some View {
        if let wotd = wotdDetail {
            if isRegularSplit {
                Button {
                    padSelection = .word(wotd.id)
                    detailPath = []
                } label: {
                    wordOfTheDayCard(wotd)
                }
                .buttonStyle(.plain)
                .wurdaPointerHover()
            } else {
                Button {
                    compactPath.append(.word(wotd.id))
                } label: {
                    wordOfTheDayCard(wotd)
                }
                .buttonStyle(.plain)
            }
        } else if let wotdIndex = appState.wordIndex.flatMap({ FeaturedContent.pickWordOfTheDay(from: $0) }) {
            let card = SectionCard(title: "Word of the day") {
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
            if isRegularSplit {
                Button {
                    padSelection = .word(wotdIndex.id)
                    detailPath = []
                } label: {
                    card
                }
                .buttonStyle(.plain)
                .wurdaPointerHover()
            } else {
                Button {
                    compactPath.append(.word(wotdIndex.id))
                } label: {
                    card
                }
                .buttonStyle(.plain)
            }
        }

        if !carvedEntries.isEmpty {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                Text("Carved in runes")
                    .wurdaSectionHeadingStyle()
                    .accessibilityAddTraits(.isHeader)

                VStack(spacing: 0) {
                    ForEach(Array(carvedEntries.enumerated()), id: \.element.id) { idx, item in
                        let rowLabel = VStack(alignment: .leading, spacing: 2) {
                            Text(WurdaTypography.lemmaDisplayString(item.lemma))
                                .font(WurdaTypography.lemmaList)
                                .foregroundStyle(WurdaColor.textPrimary)
                            Text(item.gloss)
                                .font(WurdaTypography.body)
                                .foregroundStyle(WurdaColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                        .padding(.vertical, WurdaSpace.s2)
                        .padding(.horizontal, isRegularSplit ? WurdaSpace.s2 : 0)
                        .background {
                            if isRegularSplit && effectivePadSelection == .word(item.id) {
                                RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                                    .fill(WurdaColor.bgHover)
                            }
                        }
                        .contentShape(Rectangle())

                        if isRegularSplit {
                            Button {
                                padSelection = .word(item.id)
                                detailPath = []
                            } label: {
                                rowLabel
                            }
                            .buttonStyle(.plain)
                            .wurdaPointerHover()
                        } else {
                            Button {
                                compactPath.append(.word(item.id))
                            } label: {
                                rowLabel
                            }
                            .buttonStyle(.plain)
                        }

                        if idx < carvedEntries.count - 1 && !isRegularSplit {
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
            if let result = try? await engine.entry(EntryRequest(idOrLemma: wotd.id, language: AppConfig.current.languageCode, withRunes: true)),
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

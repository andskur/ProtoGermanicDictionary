import SwiftUI
import WurdaDesign
import WurdaDesignUI

public struct MoreTabView: View {
    @Bindable var appState: AppState
    let metadata: LoadedPackMetadata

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
        }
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

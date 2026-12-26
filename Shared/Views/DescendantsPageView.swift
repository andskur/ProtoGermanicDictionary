import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

/// Shared full descendants tree page reusable on iPhone, iPad, and Mac.
public struct DescendantsPageView: View {
    @Bindable var appState: AppState
    let entryID: String
    let lemma: String
    let gloss: String
    let attested: Bool
    let maxWidth: CGFloat

    @State private var result: DescendantsResult?
    @State private var isLoading = true
    @State private var loadError: String?

    public init(
        appState: AppState,
        entryID: String,
        lemma: String,
        gloss: String,
        attested: Bool,
        maxWidth: CGFloat = 700
    ) {
        self.appState = appState
        self.entryID = entryID
        self.lemma = lemma
        self.gloss = gloss
        self.attested = attested
        self.maxWidth = maxWidth
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                Text("Descendants")
                    .font(WurdaTypography.title)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                if isLoading {
                    ProgressView("Loading descendants...")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, WurdaSpace.s6)
                } else if let loadError {
                    Text(loadError)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.accent)
                } else if let result, !result.nodes.isEmpty {
                    let summary = gloss.isEmpty
                        ? "\(lemma) in \(result.languageCount) later \(result.languageCount == 1 ? "language" : "languages"). Tap a branch to close or open it."
                        : "\(lemma) \u{201C}\(gloss)\u{201D} in \(result.languageCount) later \(result.languageCount == 1 ? "language" : "languages"). Tap a branch to close or open it."
                    Text(summary)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .wurdaSelectableText()

                    SectionCard {
                        DescendantsTree(
                            nodes: AppFormatting.mapMergedDescendants(result.nodes),
                            maxDepth: nil,
                            collapsible: true,
                            initiallyExpanded: true
                        )
                    }

                    Text("Source: Wiktionary, \(lemma.hasPrefix("*") ? String(lemma.dropFirst()) : lemma), \(AppConfig.current.wiktionaryLicenseName)")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                } else {
                    Text("No descendants listed for this word.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
            }
            .padding(.horizontal, WurdaSpace.s4)
            .padding(.vertical, WurdaSpace.s3)
            .frame(maxWidth: maxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(WurdaColor.bgPage)
        .task(id: entryID) {
            await loadDescendants()
        }
    }

    private func loadDescendants() async {
        isLoading = true
        loadError = nil
        guard let engine = appState.engine else {
            loadError = "Dictionary engine is unavailable."
            isLoading = false
            return
        }
        do {
            result = try await engine.descendants(entryID)
        } catch {
            loadError = "Could not load descendants."
        }
        isLoading = false
    }
}

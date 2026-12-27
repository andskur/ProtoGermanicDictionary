import SwiftUI
import WurdaDesign
import WurdaDesignUI

/// Shared guide explaining attested, reconstructed, name builder, and descendant labels.
public struct LabelsGuideContentView: View {
    let maxWidth: CGFloat
    let headerTitle: String?

    public init(maxWidth: CGFloat = 700, headerTitle: String? = nil) {
        self.maxWidth = maxWidth
        self.headerTitle = headerTitle
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                if let headerTitle {
                    Text(headerTitle)
                        .font(WurdaTypography.title)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                }

                SectionCard(title: "Word labels") {
                    VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                            LabelPill(.attested)
                            Text("The word is matched to a real early runic carving in the bundled inscriptions pack. Only headword runes that match a carving of the whole word are marked attested.")
                                .font(WurdaTypography.body)
                                .foregroundStyle(WurdaColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .wurdaSelectableText()
                        }

                        Divider().overlay(WurdaColor.border)

                        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                            LabelPill(.reconstructed)
                            Text("The word or form is reconstructed from later Germanic languages using comparative linguistics. A leading asterisk (*) marks a reconstructed form, such as *wulfaz or *stainaz.")
                                .font(WurdaTypography.body)
                                .foregroundStyle(WurdaColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .wurdaSelectableText()
                        }
                    }
                }

                SectionCard(title: "Generated forms and drafts") {
                    VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                        Text("Every generated table form and every draft inscription is always labelled reconstructed, even when its spelling happens to match a carved word.")
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .wurdaSelectableText()
                        Text("The Wurda engine decides every label. This app never upgrades a form to attested on its own.")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                SectionCard(title: "Name builder labels") {
                    VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                        nameRow(label: "attested", detail: "The full compound name appears in an early runic inscription.")
                        Divider().overlay(WurdaColor.border)
                        nameRow(label: "known", detail: "The name is recorded in later sources as a historical Germanic name.")
                        Divider().overlay(WurdaColor.border)
                        nameRow(label: "new", detail: "Both elements are well formed and combine cleanly, but no exact historical record is in the pack.")
                        Divider().overlay(WurdaColor.border)
                        nameRow(label: "guessed", detail: "The combination relies on uncertain or approximate stem rules.")
                    }
                }

                SectionCard(title: "Descendants") {
                    Text("When a descendant is written in runes, Gothic, Yiddish, or another non-Latin script, the app displays Wiktionary's verbatim Latin spelling in a quieter colour right after it. When Wiktionary has no Latin spelling for a term, only the original script is shown.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .wurdaSelectableText()
                }
            }
            .padding(.horizontal, WurdaSpace.s4)
            .padding(.vertical, WurdaSpace.s3)
            .frame(maxWidth: maxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(WurdaColor.bgPage)
    }

    private func nameRow(label: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s1) {
            Text(label)
                .font(WurdaTypography.bodySemibold)
                .foregroundStyle(WurdaColor.textPrimary)
            Text(detail)
                .font(WurdaTypography.small)
                .foregroundStyle(WurdaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

import SwiftUI
import WurdaDesign

public struct MoreTabView: View {
    let metadata: LoadedPackMetadata

    public init(metadata: LoadedPackMetadata) {
        self.metadata = metadata
    }

    public var body: some View {
        NavigationStack {
            List {
                Section("Data packs") {
                    LabeledContent("Lexicon", value: metadata.lexiconVersion)
                    LabeledContent("Words", value: "\(metadata.entryCount)")
                    LabeledContent("Inscriptions", value: "\(metadata.inscriptionsVersion) (\(metadata.inscriptionCount))")
                    LabeledContent("Engine", value: metadata.wurdaVersion)
                }
                Section("Credits") {
                    Text("Dictionary data: Wiktionary via kaikki.org (CC BY-SA 4.0).")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                    Text("Based on the Scandinavian Runic-text Database, Uppsala University (ODbL).")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .navigationTitle("More")
        }
    }
}

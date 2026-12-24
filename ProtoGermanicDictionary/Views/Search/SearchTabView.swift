import SwiftUI
import WurdaDesign

public struct SearchTabView: View {
    let metadata: LoadedPackMetadata

    public init(metadata: LoadedPackMetadata) {
        self.metadata = metadata
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("\(metadata.entryCount.formatted(.number.locale(Locale(identifier: "en_US")))) Proto-Germanic words ready offline.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)

                    Text("Dictionary: Wiktionary via kaikki.org (CC BY-SA 4.0). Inscriptions: Based on the Scandinavian Runic-text Database, Uppsala University (ODbL).")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
                .padding(16)
                .frame(maxWidth: 700, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .navigationTitle("Search")
        }
    }
}

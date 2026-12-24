import SwiftUI
import WurdaDesign

public struct VerseTabView: View {
    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Find alliterating and rhyming Proto-Germanic words.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
                .padding(16)
                .frame(maxWidth: 700, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .navigationTitle("Verse")
        }
    }
}

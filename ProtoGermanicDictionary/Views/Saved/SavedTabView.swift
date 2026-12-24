import SwiftUI
import WurdaDesign

public struct SavedTabView: View {
    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Saved words, side-by-side comparison, and draft inscriptions live on this device.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
                .padding(16)
                .frame(maxWidth: 700, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .navigationTitle("Saved")
        }
    }
}

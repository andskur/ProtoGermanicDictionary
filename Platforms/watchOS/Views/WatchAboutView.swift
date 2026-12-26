import SwiftUI
import WurdaDesign

struct WatchAboutView: View {
    let metadata: LoadedPackMetadata

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.1.0"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(AppConfig.current.appDisplayName)
                        .font(WurdaTypography.bodySemibold)
                        .foregroundStyle(WatchPalette.textPrimary)
                    Text("Version \(appVersion)")
                        .font(WurdaTypography.label)
                        .foregroundStyle(WatchPalette.textSecondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("DATA")
                        .font(WurdaTypography.custom(WurdaFonts.interSemiBold, size: 11, relativeTo: .caption2))
                        .foregroundStyle(WatchPalette.textSecondary)
                    Text("Lexicon: \(metadata.lexiconVersion)")
                        .font(WurdaTypography.custom(WurdaFonts.interRegular, size: 12, relativeTo: .caption))
                        .foregroundStyle(WatchPalette.textPrimary.opacity(0.9))
                    Text("Inscriptions: \(metadata.inscriptionsVersion)")
                        .font(WurdaTypography.custom(WurdaFonts.interRegular, size: 12, relativeTo: .caption))
                        .foregroundStyle(WatchPalette.textPrimary.opacity(0.9))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("CREDITS")
                        .font(WurdaTypography.custom(WurdaFonts.interSemiBold, size: 11, relativeTo: .caption2))
                        .foregroundStyle(WatchPalette.textSecondary)
                    Text(AppConfig.current.inscriptionsCredit)
                        .font(WurdaTypography.custom(WurdaFonts.interRegular, size: 12, relativeTo: .caption))
                        .foregroundStyle(WatchPalette.textPrimary.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(AppConfig.current.wiktionaryCreditFull)
                        .font(WurdaTypography.custom(WurdaFonts.interRegular, size: 12, relativeTo: .caption))
                        .foregroundStyle(WatchPalette.textPrimary.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text("Offline. No account. No tracking.")
                    .font(WurdaTypography.custom(WurdaFonts.interRegular, size: 11, relativeTo: .caption2))
                    .foregroundStyle(WatchPalette.textMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, WurdaSpace.s2)
            .padding(.bottom, WurdaSpace.s4)
        }
        .background(Color.black)
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}

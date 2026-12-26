import AppKit
import SwiftUI
import WurdaDesign

public struct MacAboutWindowView: View {
    let metadata: LoadedPackMetadata?

    public init(metadata: LoadedPackMetadata?) {
        self.metadata = metadata
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.1.0"
    }

    private var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "3"
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                HStack(spacing: WurdaSpace.s4) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(AppConfig.current.appDisplayName)
                            .font(WurdaTypography.title)
                            .foregroundStyle(WurdaColor.textPrimary)
                        Text("Version \(appVersion) (\(buildNumber))")
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textSecondary)
                    }
                }

                if let metadata {
                    Divider().overlay(WurdaColor.border)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("DATA VERSIONS")
                            .wurdaSectionHeadingStyle()
                        Text("Lexicon: \(metadata.lexiconVersion) (\(AppFormatting.formatCount(metadata.entryCount)) words)")
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .wurdaSelectableText()
                        Text("Inscriptions: \(metadata.inscriptionsVersion) (\(AppFormatting.formatCount(metadata.inscriptionCount)) inscriptions)")
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .wurdaSelectableText()
                        Text("Engine: \(metadata.wurdaVersion)")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .wurdaSelectableText()
                    }
                }

                Divider().overlay(WurdaColor.border)

                VStack(alignment: .leading, spacing: 6) {
                    Text("CREDITS AND LICENCES")
                        .wurdaSectionHeadingStyle()
                    Text(AppConfig.current.wiktionaryCreditFull)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .wurdaSelectableText()
                    Text(AppConfig.current.inscriptionsCredit)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .wurdaSelectableText()
                    Text(AppConfig.current.appLicenseSummary)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .wurdaSelectableText()

                    ForEach(AppConfig.current.fontCredits) { credit in
                        Text("\(credit.name): \(credit.copyright)")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .wurdaSelectableText()
                    }
                }

                Text("Offline. No account. No tracking. No ads.")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textMuted)
            }
            .padding(WurdaSpace.s5)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 480, height: 550)
        .background(WurdaColor.bgPage)
    }
}

public struct MacLabelsGuideWindowView: View {
    public init() {}

    public var body: some View {
        LabelsGuideContentView(maxWidth: 720)
            .frame(minWidth: 520, minHeight: 480)
    }
}

public struct MacDataLicencesWindowView: View {
    let metadata: LoadedPackMetadata?

    public init(metadata: LoadedPackMetadata?) {
        self.metadata = metadata
    }

    public var body: some View {
        if let metadata {
            DataLicencesContentView(metadata: metadata, maxWidth: 720)
                .frame(minWidth: 520, minHeight: 500)
        } else {
            Text("Dictionary data is still loading.")
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.textSecondary)
                .frame(minWidth: 420, minHeight: 240)
                .background(WurdaColor.bgPage)
        }
    }
}

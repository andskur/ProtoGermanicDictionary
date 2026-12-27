import SwiftUI
import WurdaDesign
import WurdaDesignUI

/// Shared data versions, source attributions, and licence notices view.
public struct DataLicencesContentView: View {
    let metadata: LoadedPackMetadata
    let maxWidth: CGFloat
    let headerTitle: String?
    @State private var showFullOFL = false

    public init(metadata: LoadedPackMetadata, maxWidth: CGFloat = 700, headerTitle: String? = nil) {
        self.metadata = metadata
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

                SectionCard(title: "Installed data packs") {
                    VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                        LabeledContent("Lexicon", value: metadata.lexiconVersion)
                        LabeledContent("Words", value: AppFormatting.formatCount(metadata.entryCount))
                        LabeledContent("Inscriptions", value: "\(metadata.inscriptionsVersion) (\(AppFormatting.formatCount(metadata.inscriptionCount)))")
                        LabeledContent("Engine", value: metadata.wurdaVersion)
                        Text("Every data pack is signed and checked offline before the app opens it.")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, WurdaSpace.s1)
                    }
                    .font(WurdaTypography.body)
                    .wurdaSelectableText()
                }

                SectionCard(title: "Dictionary data (CC BY-SA 4.0)") {
                    VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                        Text(AppConfig.current.wiktionaryCreditFull)
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .wurdaSelectableText()
                        Link("Read CC BY-SA 4.0", destination: IssueReportURL.wiktionaryLicenseURL)
                            .font(WurdaTypography.small.weight(.semibold))
                            .foregroundStyle(WurdaColor.accent)
                            .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                            .wurdaPointerHover()
                    }
                }

                SectionCard(title: "Runic inscriptions (ODbL)") {
                    VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                        Text(AppFormatting.rundataCredit)
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .wurdaSelectableText()
                        HStack(spacing: WurdaSpace.s4) {
                            Link("Read ODbL 1.0", destination: IssueReportURL.rundataLicenseURL)
                                .font(WurdaTypography.small.weight(.semibold))
                                .foregroundStyle(WurdaColor.accent)
                                .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                                .wurdaPointerHover()
                            Link("Rundata source", destination: IssueReportURL.rundataSourceURL)
                                .font(WurdaTypography.small.weight(.semibold))
                                .foregroundStyle(WurdaColor.accent)
                                .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                                .wurdaPointerHover()
                        }
                    }
                }

                SectionCard(title: "Bundled fonts (SIL OFL 1.1)") {
                    VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                        Text("All fonts are bundled locally. None are fetched from a network.")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        ForEach(Array(AppConfig.current.fontCredits.enumerated()), id: \.element.id) { idx, credit in
                            if idx > 0 {
                                Divider().overlay(WurdaColor.border)
                            }
                            fontRow(name: credit.name, copyright: credit.copyright)
                        }

                        Button {
                            showFullOFL.toggle()
                        } label: {
                            Text(showFullOFL ? "Hide SIL OFL 1.1 text" : "Show SIL OFL 1.1 text")
                                .font(WurdaTypography.small.weight(.semibold))
                                .foregroundStyle(WurdaColor.accent)
                                .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .wurdaPointerHover()

                        if showFullOFL {
                            Text(Self.silOFLNotice)
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .wurdaSelectableText()
                        }

                        Link("SIL Open Font License 1.1", destination: IssueReportURL.silOFLLicenseURL)
                            .font(WurdaTypography.small.weight(.semibold))
                            .foregroundStyle(WurdaColor.accent)
                            .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                            .wurdaPointerHover()
                    }
                }

                SectionCard(title: "App code and libraries") {
                    VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                        Text(AppConfig.current.appLicenseSummary)
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .wurdaSelectableText()
                        Link("Source code on GitHub", destination: IssueReportURL.appSourceURL)
                            .font(WurdaTypography.small.weight(.semibold))
                            .foregroundStyle(WurdaColor.accent)
                            .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                            .wurdaPointerHover()
                        Link("Download signed data packs", destination: IssueReportURL.releasesURL)
                            .font(WurdaTypography.small.weight(.semibold))
                            .foregroundStyle(WurdaColor.accent)
                            .frame(minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                            .wurdaPointerHover()
                    }
                }
            }
            .padding(.horizontal, WurdaSpace.s4)
            .padding(.vertical, WurdaSpace.s3)
            .frame(maxWidth: maxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(WurdaColor.bgPage)
    }

    private func fontRow(name: String, copyright: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name)
                .font(WurdaTypography.bodySemibold)
                .foregroundStyle(WurdaColor.textPrimary)
            Text(copyright)
                .font(WurdaTypography.small)
                .foregroundStyle(WurdaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private static let silOFLNotice = """
SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007

Permission is hereby granted, free of charge, to any person obtaining a copy of the Font Software, to use, study, copy, merge, embed, modify, redistribute, and sell modified and unmodified copies of the Font Software, subject to the following conditions:

1) Neither the Font Software nor any of its individual components, in Original or Modified Versions, may be sold by itself.

2) Original or Modified Versions of the Font Software may be bundled, redistributed and/or sold with any software, provided that each copy contains the above copyright notice and this license.

3) No Modified Version of the Font Software may use the Reserved Font Name(s) unless explicit written permission is granted by the corresponding Copyright Holder.

4) The name(s) of the Copyright Holder(s) or the Author(s) of the Font Software shall not be used to promote, endorse or advertise any Modified Version, except to acknowledge the contribution(s) of the Copyright Holder(s) and the Author(s) or with their explicit written permission.

5) The Font Software, modified or unmodified, in part or in whole, must be distributed entirely under this license, and must not be distributed under any other license.

THE FONT SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED.
"""
}

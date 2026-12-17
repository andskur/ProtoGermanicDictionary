//
//  WiktionaryAttributionNoticeView.swift
//  ProtoGermanicDictionary
//
//  Created by Andrey Skurlatov on 17/12/2026.
//

import SwiftUI

/// Displays a compact Wiktionary attribution and CC BY-SA 4.0 licence notice with separate links.
struct WiktionaryAttributionNoticeView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(WiktionaryAttribution.entryNoticeText)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                Link(WiktionaryAttribution.wiktionaryName, destination: WiktionaryAttribution.wiktionaryURL)
                Link(WiktionaryAttribution.licenseShortName, destination: WiktionaryAttribution.ccBySaURL)
            }
            .font(.caption)
        }
    }
}

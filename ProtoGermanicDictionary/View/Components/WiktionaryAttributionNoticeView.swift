//
//  WiktionaryAttributionNoticeView.swift
//  ProtoGermanicDictionary
//
//  Created by Andrey Skurlatov on 17/12/2026.
//

import SwiftUI

/// Displays a compact Wiktionary attribution and CC BY-SA 4.0 licence notice with clickable links.
struct WiktionaryAttributionNoticeView: View {
    let entryURL: URL?

    var body: some View {
        Text(WiktionaryAttribution.entryNoticeAttributedString(entryURL: entryURL))
            .font(.caption)
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

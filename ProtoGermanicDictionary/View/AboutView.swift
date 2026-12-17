//
//  AboutView.swift
//  ProtoGermanicDictionary
//
//  Created by Andrey Skurlatov on 17/12/2026.
//

import SwiftUI

/// Displays app information, Wiktionary attribution, and CC BY-SA 4.0 licence details.
struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    private var appVersion: String {
        let shortVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(shortVersion) (\(buildNumber))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Proto-Germanic Dictionary") {
                    Text("Explore reconstructed Proto-Germanic lemmas, English translations, and inflection tables.")
                        .foregroundColor(.secondary)

                    HStack {
                        Text("Version")
                        Spacer()
                        Text(appVersion)
                            .foregroundColor(.secondary)
                    }
                }

                Section("Data Source and Attribution") {
                    Text(WiktionaryAttribution.aboutSummary)
                        .foregroundColor(.secondary)

                    Text(WiktionaryAttribution.warrantyDisclaimer)
                        .foregroundColor(.secondary)

                    Link(destination: WiktionaryAttribution.wiktionaryURL) {
                        Label("Visit English Wiktionary", systemImage: "safari")
                    }

                    Link(destination: WiktionaryAttribution.ccBySaURL) {
                        Label("CC BY-SA 4.0 License", systemImage: "doc.text")
                    }
                }

                Section("App License") {
                    Text(WiktionaryAttribution.appLicenseSummary)
                        .foregroundColor(.secondary)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("About")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 400)
        #endif
    }
}

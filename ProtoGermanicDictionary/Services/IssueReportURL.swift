import Foundation

/// Builds GitHub issue links for reporting dictionary or inscription data issues.
/// Only the entry identifier is prefilled; no device, usage, or user data is added.
public enum IssueReportURL {
    public static let baseURLString = "https://github.com/andskur/wurda-lexicon-data/issues/new"
    public static let releasesURL = URL(string: "https://github.com/andskur/wurda-lexicon-data/releases")!
    public static let wiktionaryLicenseURL = URL(string: "https://creativecommons.org/licenses/by-sa/4.0/")!
    public static let rundataLicenseURL = URL(string: "https://opendatacommons.org/licenses/odbl/1-0/")!
    public static let rundataSourceURL = URL(string: "https://www.nordiska.uu.se/forskn/samnord.htm")!
    public static let silOFLLicenseURL = URL(string: "https://scripts.sil.org/OFL")!
    public static let appSourceURL = URL(string: "https://github.com/andskur/ProtoGermanicDictionary")!

    /// Returns a URL that opens a new issue in `wurda-lexicon-data`.
    /// When `entryID` is provided, only that identifier is included in the title and body.
    public static func build(entryID: String? = nil) -> URL {
        guard var components = URLComponents(string: baseURLString) else {
            return URL(string: baseURLString)!
        }
        if let entryID = entryID?.trimmingCharacters(in: .whitespacesAndNewlines), !entryID.isEmpty {
            components.queryItems = [
                URLQueryItem(name: "title", value: "Data issue: \(entryID)"),
                URLQueryItem(name: "body", value: "Entry ID: `\(entryID)`\n\nWhat looks wrong?\n"),
            ]
        }
        return components.url ?? URL(string: baseURLString)!
    }
}

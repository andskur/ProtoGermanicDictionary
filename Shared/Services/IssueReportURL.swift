import Foundation

/// Builds GitHub issue links for reporting dictionary or inscription data issues.
/// Only the entry identifier is prefilled; no device, usage, or user data is added.
public enum IssueReportURL {
    public static var baseURLString: String { AppConfig.current.issueReportBaseURLString }
    public static var releasesURL: URL { AppConfig.current.dataReleasesURL }
    public static var wiktionaryLicenseURL: URL { AppConfig.current.wiktionaryLicenseURL }
    public static var rundataLicenseURL: URL { AppConfig.current.inscriptionsLicenseURL }
    public static var rundataSourceURL: URL { AppConfig.current.inscriptionsSourceURL }
    public static var silOFLLicenseURL: URL { AppConfig.current.silOFLLicenseURL }
    public static var appSourceURL: URL { AppConfig.current.appSourceURL }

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

# App Store Connect Privacy Answers (Version 2.1)

## Data Collection

- **Do you or your third-party partners collect data from this app?**
  - **No** (Select **Data Not Collected**).

## Details (iPhone, iPad, Mac, and Apple Watch)

- No accounts or sign-in.
- No analytics, telemetry, crash reporting, or advertising SDKs.
- No network requests made by the app on its own.
- The Mac app runs in the App Sandbox with hardened runtime and only the `com.apple.security.files.user-selected.read-write` entitlement (no network entitlement).
- Both signed data packs (lexicon `2026.10.01-3` and inscriptions `2026.12.20-1`) and the word index are bundled inside every target and verified offline before opening.
- Saved words sync locally between a user's paired iPhone and Apple Watch using Apple's WatchConnectivity framework. No server or iCloud is used. Draft inscriptions stay on the device where they were created unless the user explicitly taps **Export**.
- External links (Wiktionary source pages, licence pages, signed pack releases, and "Report a mistake" on GitHub) open in the user's browser only when tapped. "Report a mistake" prefills only the entry identifier.

## Privacy Policy URL

Keep the existing public Privacy Policy URL pointing to `PrivacyPolicy.md` at the root of `wurdanet/ProtoGermanicDictionary`. It covers version 1.0 (Wiktionary download on first launch), version 2.0 (completely offline), and version 2.1+ (offline with local WatchConnectivity saved-words sync between iPhone and Apple Watch).

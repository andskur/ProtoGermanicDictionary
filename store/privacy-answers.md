# App Store Connect Privacy Answers (Version 2.0)

## Data Collection

- **Do you or your third-party partners collect data from this app?**
  - **No** (Select **Data Not Collected**).

## Details

- No accounts or sign-in.
- No analytics, telemetry, crash reporting, or advertising SDKs.
- No network requests made by the app on its own.
- Both signed data packs (lexicon `2026.10.01-3` and inscriptions `2026.12.20-1`) and the word index are bundled inside the app and verified offline before opening.
- Saved words and draft inscriptions stay strictly on the user's device unless the user explicitly taps **Export**.
- External links (Wiktionary source pages, licence pages, signed pack releases, and "Report a mistake" on GitHub) open in the user's browser only when tapped. "Report a mistake" prefills only the entry identifier.

## Privacy Policy URL

Keep the existing public Privacy Policy URL pointing to `PrivacyPolicy.md` at the root of `andskur/ProtoGermanicDictionary`. It covers both version 1.0 (Wiktionary download on first launch) and version 2.0+ (completely offline).

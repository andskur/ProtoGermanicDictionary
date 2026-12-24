# Proto-Germanic Dictionary

Offline Proto-Germanic dictionary, Elder Futhark rune tools, verse helpers, saved words, word comparison, and draft inscriptions for iPhone and iPad (iOS 17 and later).

Version 2.0 replaces the earlier version 1.0 Wiktionary downloader inside the same App Store listing (`Andskur.ProtoGermanicDictionary`). All linguistic rules come from [`wurda-swift`](https://github.com/andskur/wurda-swift) and shared visual tokens and components come from [`wurda-design`](https://github.com/andskur/wurda-design).

The earlier version 1.0 codebase remains available in git history.

## Design

The 14 approved mockup screens live in `design/`.

## Building and testing locally

Signed data packs and the generated word index are downloaded and built locally and are never committed to this repository.

```sh
./scripts/fetch-packs.sh
./scripts/build-word-index.sh
xcodebuild test \
  -project ProtoGermanicDictionary.xcodeproj \
  -scheme ProtoGermanicDictionary \
  -destination "platform=iOS Simulator,name=iPhone 16" \
  CODE_SIGNING_ALLOWED=NO
```

The app verifies pack signatures offline before opening them and makes no network requests on its own. Links open in your browser only when tapped.

## Data and licences

- Dictionary data: English Wiktionary contributors via kaikki.org (wiktextract; Tatu Ylonen, LREC 2022) and Wurda contributors, CC BY-SA 4.0.
- Inscription data: Based on the Scandinavian Runic-text Database, Uppsala University (ODbL).
- Code license: [MIT License](LICENSE).
- Privacy policy: [PrivacyPolicy.md](PrivacyPolicy.md).

# Proto-Germanic Dictionary

Offline Proto-Germanic dictionary, Elder Futhark rune tools, verse helpers, saved words, word comparison, and draft inscriptions for iPhone, iPad (iOS 17 and later), Mac (macOS 14 and later, Apple silicon and Intel), and Apple Watch (watchOS 27 and later, standalone).

Version 2.1 brings native iPad split views, a native Mac app, and a standalone Apple Watch app inside the same free App Store listing (`Andskur.ProtoGermanicDictionary`). All linguistic rules come from [`wurda-swift`](https://github.com/wurdanet/wurda-swift) and shared visual tokens and components come from [`wurda-design`](https://github.com/wurdanet/wurda-design).

The earlier version 1.0 codebase remains available in git history.

## Building and testing locally

Signed data packs and the generated word index are downloaded and built locally and are never committed to this repository.

```sh
./scripts/fetch-packs.sh
./scripts/build-word-index.sh
./scripts/fetch-photos.sh
./scripts/fetch-map-data.sh
```

Run tests for each platform:

```sh
# iPhone and iPad
xcodebuild test \
  -project ProtoGermanicDictionary.xcodeproj \
  -scheme ProtoGermanicDictionary \
  -destination "platform=iOS Simulator,name=iPhone 17 Pro" \
  CODE_SIGNING_ALLOWED=NO

# Mac (Apple silicon and Intel)
xcodebuild test \
  -project ProtoGermanicDictionary.xcodeproj \
  -scheme ProtoGermanicDictionaryMac \
  -destination "platform=macOS" \
  CODE_SIGNING_ALLOWED=NO

# Apple Watch (standalone)
xcodebuild test \
  -project ProtoGermanicDictionary.xcodeproj \
  -scheme ProtoGermanicDictionaryWatch \
  -destination "platform=watchOS Simulator,name=Apple Watch Series 12 (46mm)" \
  CODE_SIGNING_ALLOWED=NO
```

The app verifies pack signatures offline before opening them and makes no network requests on its own. On iPhone and Apple Watch, saved words sync directly between your paired devices using Apple's WatchConnectivity framework without a server or iCloud. Links open in your browser only when tapped.

## CI and release gate

Pull requests and `main` pushes run a sampled alphabet jump pass (`a`, `h`, `s`, `þ`, `w`, `-` forwards and `w`, `a` backwards) and share the `ios-xcode-27-sample` marker so identical code is skipped after merge. Local runs, nightly scheduled runs, and manual `workflow_dispatch` runs with `full` enabled test all 22 letters (and CI records `ios-xcode-27-full` for nightly and `full` runs). Before submitting an app build to the App Store, a `CI` run with `full` enabled must be green on the exact commit.

## Data and licences

- Dictionary data: English Wiktionary contributors via kaikki.org (wiktextract; Tatu Ylonen, LREC 2022) and Wurda contributors, CC BY-SA 4.0.
- Inscription data: Based on the Scandinavian Runic-text Database, Uppsala University (ODbL).
- Inscription photos: 152 openly licensed WebP photos and drawings of 106 early Scandinavian inscriptions (with 106 square WebP thumbnails for inscription lists) bundled offline for iPhone, iPad, and Mac (not included in the Apple Watch app), from [`wurda-inscriptions` (`photos-2026.12.28-2`)](https://github.com/wurdanet/wurda-inscriptions/releases/tag/photos-2026.12.28-2). Licences: Public domain, Public Domain Mark 1.0, CC BY 2.5/4.0, CC BY-SA 2.0/2.5/3.0/4.0. Sources: National Museum of Denmark, Swedish National Heritage Board, Swedish History Museum, and Wikimedia Commons.
- Map outline: Natural Earth (public domain). Find places: Rundata (ODbL 1.0 / DbCL 1.0); towns and sites: Wikidata (CC0). Filter data: derived from Rundata (ODbL 1.0 / DbCL 1.0) and RuneS (CC BY-SA 4.0). Bundled offline for iPhone, iPad, and Mac only (not included in the Apple Watch app).
- Fonts: Wurda Runes (MIT License) for runes, with Noto Sans Runic (SIL OFL 1.1) kept as fallback for signs it lacks; Inter, Source Serif 4, and Noto Sans Gothic (SIL OFL 1.1).
- Code license: [MIT License](LICENSE).
- Engine library (`wurda-swift`): Mozilla Public License 2.0 (MPL-2.0).
- Privacy policy: [PrivacyPolicy.md](PrivacyPolicy.md).

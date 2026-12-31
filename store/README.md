# App Store Preparation Notes

This folder holds the store metadata, privacy answers, and real-data screenshots for version 2.4.0 (`Andskur.ProtoGermanicDictionary`, Watch app `Andskur.ProtoGermanicDictionary.watchkitapp`).

## Metadata limits

- Name: 25 / 30 characters (`name-and-subtitle.txt`)
- Subtitle: 27 / 30 characters (`name-and-subtitle.txt`)
- Keywords: under 100 bytes UTF-8 (`keywords.txt`), comma-separated, no spaces after commas, no repeats of Name or Subtitle words
- Description: under 4,000 characters (`description.txt`)
- What's New: under 4,000 characters (`whats-new.txt`)

Mac App Store metadata sits in `store/mac/`.

## Screenshots

All screenshots are flattened opaque RGB PNGs with no alpha channel, captured with the real signed data packs:

- `screenshots/iphone-6.9/`: 1320 x 2868 (iPhone 16 Pro Max)
- `screenshots/ipad-13/`: 2752 x 2064 (iPad Pro 13-inch M5, landscape split view)
- `screenshots/mac-2880x1800/`: 2880 x 1800 (native macOS app)
- `screenshots/watch-422x514/`: 422 x 514 (Apple Watch Ultra 4 49mm)

Before submitting, confirm version 2.3.1 is live on the App Store, compare build numbers against `CURRENT_PROJECT_VERSION` (`12`), and verify a `CI` workflow run with `full` enabled (all 22 alphabet letters, ignoring green tree markers) is green on the exact commit being submitted.

# App Store Preparation Notes

This folder holds the store metadata, privacy answers, and real-data screenshots for version 2.0.0 (`Andskur.ProtoGermanicDictionary`).

## Metadata limits

- Name: 25 / 30 characters (`name-and-subtitle.txt`)
- Subtitle: 27 / 30 characters (`name-and-subtitle.txt`)
- Keywords: 96 / 100 bytes UTF-8 (`keywords.txt`), comma-separated, no spaces after commas, no repeats of Name or Subtitle words
- Description: under 4,000 characters (`description.txt`)
- What's New: under 4,000 characters (`whats-new.txt`)

## Screenshots

All screenshots are flattened RGB PNGs with no alpha channel, captured from simulators running the real signed data packs:

- `screenshots/iphone-6.9/`: 1320 x 2868 (iPhone 16 Pro Max)
- `screenshots/ipad-13/`: 2064 x 2752 (iPad Pro 13-inch M4)

Before submitting, compare the live App Store version against `MARKETING_VERSION` (`2.0.0`) and bump `CURRENT_PROJECT_VERSION` if needed.

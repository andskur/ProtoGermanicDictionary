import Foundation

/// Hand-picked entry IDs and Word of the Day rules matching the web reference.
/// Holds identifiers only; glosses, runes, readings, and dates come from the packs.
public enum FeaturedContent {
    public struct CarvedItem: Identifiable, Sendable, Equatable {
        public var id: String { entryId }
        public let entryId: String
        public let signum: String
    }

    public static var wotdAllowedPOS: Set<String> { AppConfig.current.wotdAllowedPOS }
    public static var wotdExcludedIDs: Set<String> { AppConfig.current.wotdExcludedIDs }

    public static var carvedInRunes: [CarvedItem] {
        AppConfig.current.carvedInRunes.map { CarvedItem(entryId: $0.entryId, signum: $0.signum) }
    }

    public static func wordOfTheDayPool(from index: WordIndex) -> [WordIndex.Entry] {
        var seen = Set<String>()
        var pool: [WordIndex.Entry] = []
        for entry in index.entries {
            guard entry.attested else { continue }
            guard wotdAllowedPOS.contains(entry.pos.lowercased()) else { continue }
            guard !wotdExcludedIDs.contains(entry.id) else { continue }
            guard seen.insert(entry.id).inserted else { continue }
            pool.append(entry)
        }
        pool.sort { $0.id < $1.id }
        return pool
    }

    public static func pickWordOfTheDay(from index: WordIndex, date: Date = Date()) -> WordIndex.Entry? {
        let pool = wordOfTheDayPool(from: index)
        guard !pool.isEmpty else { return nil }
        let cal = Calendar(identifier: .gregorian)
        let comps = cal.dateComponents([.year, .month, .day], from: date)
        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(secondsFromGMT: 0)!
        let utcDate = utcCal.date(from: DateComponents(year: comps.year, month: comps.month, day: comps.day)) ?? date
        let dayNumber = Int(floor(utcDate.timeIntervalSince1970 / 86_400.0))
        let count = pool.count
        let idx = ((dayNumber % count) + count) % count
        return pool[idx]
    }
}

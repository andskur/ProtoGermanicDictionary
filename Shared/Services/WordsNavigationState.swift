import CoreGraphics
import Foundation

/// Route describing the full descendants tree screen for an entry.
public struct DescendantsRoute: Hashable, Sendable {
    public let entryID: String
    public let lemma: String
    public let gloss: String
    public let attested: Bool

    public init(entryID: String, lemma: String, gloss: String, attested: Bool) {
        self.entryID = entryID
        self.lemma = lemma
        self.gloss = gloss
        self.attested = attested
    }
}

/// Push routes used inside detail navigation stacks on iPhone, iPad, and Mac.
public enum DetailPushRoute: Hashable, Sendable {
    case word(String)
    case inscription(String)
    case descendants(DescendantsRoute)
}

/// Layout rules deciding when a word page switches to two columns.
public enum WordPageLayout {
    public static let twoColumnMinWidth: CGFloat = 700

    public static func usesTwoColumns(
        availableWidth: CGFloat,
        allowTwoColumns: Bool,
        isAccessibilitySize: Bool,
        hasLeftColumnCards: Bool
    ) -> Bool {
        allowTwoColumns && !isAccessibilitySize && hasLeftColumnCards && availableWidth >= twoColumnMinWidth
    }
}

/// Preserves open word and pushed detail stack when resizing between regular split
/// layout and compact single-column layout.
public struct WordsSplitBridge: Equatable, Sendable {
    public var selectedWordID: String?
    public var detailPath: [DetailPushRoute]
    public var compactPath: [DetailPushRoute]

    public init(
        selectedWordID: String? = nil,
        detailPath: [DetailPushRoute] = [],
        compactPath: [DetailPushRoute] = []
    ) {
        self.selectedWordID = selectedWordID
        self.detailPath = detailPath
        self.compactPath = compactPath
    }

    public mutating func transitionToCompact(defaultWordID: String?) {
        if let openWord = selectedWordID {
            compactPath = [.word(openWord)] + detailPath
        } else if !detailPath.isEmpty, let fallback = defaultWordID {
            compactPath = [.word(fallback)] + detailPath
        } else {
            compactPath = []
        }
    }

    public mutating func transitionToRegular() {
        if case .word(let id) = compactPath.first {
            selectedWordID = id
            detailPath = Array(compactPath.dropFirst())
        } else if compactPath.isEmpty {
            selectedWordID = nil
            detailPath = []
        } else {
            detailPath = compactPath
        }
    }
}

/// Computes keyboard arrow movement across an ordered list of word IDs.
public enum WordsKeyboardNavigator {
    public static func areListShortcutsEnabled(isRegularPad: Bool, detailPathIsEmpty: Bool) -> Bool {
        isRegularPad && detailPathIsEmpty
    }

    public static func nextID(current: String?, in orderedIDs: [String], delta: Int) -> String? {
        guard !orderedIDs.isEmpty else { return nil }
        guard let current, let index = orderedIDs.firstIndex(of: current) else {
            return delta >= 0 ? orderedIDs.first : orderedIDs.last
        }
        let nextIndex = min(max(0, index + delta), orderedIDs.count - 1)
        return orderedIDs[nextIndex]
    }
}

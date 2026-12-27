import AppKit
import Foundation
import Observation
import SwiftUI
import Wurda

public enum MacSidebarGroup: String, CaseIterable, Identifiable, Sendable {
    case dictionary = "Dictionary"
    case tools = "Tools"
    case library = "Library"

    public var id: String { rawValue }

    public var sections: [MacSidebarSection] {
        MacSidebarSection.allCases.filter { $0.group == self }
    }
}

public enum MacSidebarSection: String, CaseIterable, Identifiable, Sendable {
    case words
    case wordOfTheDay
    case carvedInRunes
    case runes
    case names
    case verse
    case savedWords
    case compare
    case drafts

    public var id: String { rawValue }

    public var group: MacSidebarGroup {
        switch self {
        case .words, .wordOfTheDay, .carvedInRunes: return .dictionary
        case .runes, .names, .verse: return .tools
        case .savedWords, .compare, .drafts: return .library
        }
    }

    public var title: String {
        switch self {
        case .words: return "Words"
        case .wordOfTheDay: return "Word of the day"
        case .carvedInRunes: return "Carved in runes"
        case .runes: return "Runes"
        case .names: return "Names"
        case .verse: return "Verse"
        case .savedWords: return "Saved words"
        case .compare: return "Compare"
        case .drafts: return "Drafts"
        }
    }

    public var shortcutCharacter: Character {
        switch self {
        case .words: return "1"
        case .wordOfTheDay: return "2"
        case .carvedInRunes: return "3"
        case .runes: return "4"
        case .names: return "5"
        case .verse: return "6"
        case .savedWords: return "7"
        case .compare: return "8"
        case .drafts: return "9"
        }
    }

    public var systemImage: String? {
        switch self {
        case .words: return "text.book.closed"
        case .wordOfTheDay: return "sun.max"
        case .carvedInRunes: return "menucard"
        case .runes: return nil
        case .names: return "person"
        case .verse: return "text.alignleft"
        case .savedWords: return "bookmark"
        case .compare: return "rectangle.split.2x1"
        case .drafts: return "pencil"
        }
    }

    public var assetImage: String? {
        switch self {
        case .runes: return "TabRunes"
        default: return nil
        }
    }
}

public enum MacDetailDestination: Hashable, Sendable {
    case word(String)
    case inscription(String)
    case descendants(DescendantsRoute)
}

public struct MacNavigationHistory: Equatable, Sendable {
    public private(set) var backStack: [MacDetailDestination]
    public private(set) var current: MacDetailDestination?
    public private(set) var forwardStack: [MacDetailDestination]

    public init(
        backStack: [MacDetailDestination] = [],
        current: MacDetailDestination? = nil,
        forwardStack: [MacDetailDestination] = []
    ) {
        self.backStack = backStack
        self.current = current
        self.forwardStack = forwardStack
    }

    public var canGoBack: Bool {
        !backStack.isEmpty
    }

    public var canGoForward: Bool {
        !forwardStack.isEmpty
    }

    public mutating func seedIfEmpty(_ destination: MacDetailDestination) {
        if current == nil {
            current = destination
        }
    }

    public mutating func open(_ destination: MacDetailDestination) {
        guard current != destination else { return }
        if let existing = current {
            backStack.append(existing)
        }
        current = destination
        forwardStack.removeAll()
    }

    @discardableResult
    public mutating func goBack() -> MacDetailDestination? {
        guard let previous = backStack.popLast() else { return nil }
        if let existing = current {
            forwardStack.append(existing)
        }
        current = previous
        return previous
    }

    @discardableResult
    public mutating func goForward() -> MacDetailDestination? {
        guard let next = forwardStack.popLast() else { return nil }
        if let existing = current {
            backStack.append(existing)
        }
        current = next
        return next
    }
}

public enum MacClipboard {
    @MainActor
    public static func copy(_ string: String, to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
    }
}

@MainActor
@Observable
public final class MacAppModel {
    private static let sectionDefaultsKey = "mac.selectedSection"
    private static let visibilityDefaultsKey = "mac.columnVisibility"

    private let defaults: UserDefaults

    public var selectedSection: MacSidebarSection {
        didSet {
            defaults.set(selectedSection.rawValue, forKey: Self.sectionDefaultsKey)
            syncActiveMetadataForCurrentSection()
        }
    }

    public var columnVisibility: NavigationSplitViewVisibility {
        didSet {
            defaults.set(Self.encodeVisibility(columnVisibility), forKey: Self.visibilityDefaultsKey)
        }
    }

    public var wordsHistory = MacNavigationHistory()
    public var wotdHistory = MacNavigationHistory()
    public var carvedHistory = MacNavigationHistory()
    public var savedHistory = MacNavigationHistory()

    public var activeWordDetail: EntryDetail?
    public var activeInscriptionRunes: String?
    public var activeToolRunes: String?
    public var activeShareImagePayload: MacRuneSharePayload?
    public var activeToolbarTitle: String = AppConfig.current.appDisplayName
    public var copiedRunesNotice = false
    public var compareQueue: [String] = []
    public var selectedDraftID: String?
    public var wordsQuery = ""
    public var wordsFilter: WordIndexBrowsing.KindFilter = .all
    public var pendingFocusSearch = false
    public var focusSearchNonce = 0
    public var requestImportNonce = 0
    public var requestExportNonce = 0

    private var copiedResetTask: Task<Void, Never>?

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let rawSection = defaults.string(forKey: Self.sectionDefaultsKey),
           let section = MacSidebarSection(rawValue: rawSection) {
            self.selectedSection = section
        } else {
            self.selectedSection = .words
        }
        if let rawVis = defaults.string(forKey: Self.visibilityDefaultsKey) {
            self.columnVisibility = Self.decodeVisibility(rawVis)
        } else {
            self.columnVisibility = .all
        }
    }

    public var currentDestination: MacDetailDestination? {
        switch selectedSection {
        case .words: return wordsHistory.current
        case .wordOfTheDay: return wotdHistory.current
        case .carvedInRunes: return carvedHistory.current
        case .savedWords: return savedHistory.current
        case .runes, .names, .verse, .compare, .drafts: return nil
        }
    }

    public var supportsHistoryNavigation: Bool {
        switch selectedSection {
        case .words, .wordOfTheDay, .carvedInRunes, .savedWords: return true
        case .runes, .names, .verse, .compare, .drafts: return false
        }
    }

    public var canGoBack: Bool {
        switch selectedSection {
        case .words: return wordsHistory.canGoBack
        case .wordOfTheDay: return wotdHistory.canGoBack
        case .carvedInRunes: return carvedHistory.canGoBack
        case .savedWords: return savedHistory.canGoBack
        case .runes, .names, .verse, .compare, .drafts: return false
        }
    }

    public var canGoForward: Bool {
        switch selectedSection {
        case .words: return wordsHistory.canGoForward
        case .wordOfTheDay: return wotdHistory.canGoForward
        case .carvedInRunes: return carvedHistory.canGoForward
        case .savedWords: return savedHistory.canGoForward
        case .runes, .names, .verse, .compare, .drafts: return false
        }
    }

    public var currentRunesText: String? {
        switch selectedSection {
        case .runes, .names, .drafts:
            if let text = activeToolRunes, !text.isEmpty {
                return text
            }
            return nil
        case .verse, .compare:
            return nil
        case .words, .wordOfTheDay, .carvedInRunes, .savedWords:
            switch currentDestination {
            case .word:
                if let text = activeWordDetail?.runes?.text, !text.isEmpty {
                    return text
                }
                return nil
            case .inscription:
                if let text = activeInscriptionRunes, !text.isEmpty {
                    return text
                }
                return nil
            case .descendants, nil:
                return nil
            }
        }
    }

    public var isViewingWord: Bool {
        if case .word = currentDestination, activeWordDetail != nil {
            return true
        }
        return false
    }

    public func selectSection(_ section: MacSidebarSection) {
        selectedSection = section
    }

    public func openDestination(_ destination: MacDetailDestination, in section: MacSidebarSection? = nil) {
        let target = section ?? selectedSection
        switch target {
        case .words: wordsHistory.open(destination)
        case .wordOfTheDay: wotdHistory.open(destination)
        case .carvedInRunes: carvedHistory.open(destination)
        case .savedWords: savedHistory.open(destination)
        case .runes, .names, .verse, .compare, .drafts:
            wordsHistory.open(destination)
            selectedSection = .words
        }
    }

    public func goBack() {
        switch selectedSection {
        case .words: wordsHistory.goBack()
        case .wordOfTheDay: wotdHistory.goBack()
        case .carvedInRunes: carvedHistory.goBack()
        case .savedWords: savedHistory.goBack()
        case .runes, .names, .verse, .compare, .drafts: break
        }
    }

    public func goForward() {
        switch selectedSection {
        case .words: wordsHistory.goForward()
        case .wordOfTheDay: wotdHistory.goForward()
        case .carvedInRunes: carvedHistory.goForward()
        case .savedWords: savedHistory.goForward()
        case .runes, .names, .verse, .compare, .drafts: break
        }
    }

    public func triggerFind() {
        if selectedSection != .words && selectedSection != .carvedInRunes {
            selectedSection = .words
        }
        pendingFocusSearch = (selectedSection == .words)
        focusSearchNonce += 1
    }

    public func toggleSaveCurrentWord(in appState: AppState) {
        guard isViewingWord, let detail = activeWordDetail else { return }
        appState.toggleSaved(detail.id)
    }

    public func openWordInWords(_ id: String) {
        wordsQuery = ""
        wordsFilter = .all
        wordsHistory.open(.word(id))
        selectedSection = .words
    }

    public func openInscriptionInCarved(_ id: String) {
        carvedHistory.open(.inscription(id))
        selectedSection = .carvedInRunes
    }

    public func requestExportSavedData() {
        selectedSection = .savedWords
        requestExportNonce += 1
    }

    public func requestImportSavedData() {
        selectedSection = .savedWords
        requestImportNonce += 1
    }

    public func addToCompareQueue(_ entryID: String) {
        guard !compareQueue.contains(entryID) else { return }
        if compareQueue.count >= 8 {
            compareQueue.removeFirst()
        }
        compareQueue.append(entryID)
    }

    public func compareCurrentWord() {
        guard isViewingWord, let detail = activeWordDetail else { return }
        addToCompareQueue(detail.id)
        selectedSection = .compare
    }

    public func copyCurrentRunes(to pasteboard: NSPasteboard = .general) {
        guard let text = currentRunesText else { return }
        MacClipboard.copy(text, to: pasteboard)
        copiedRunesNotice = true
        copiedResetTask?.cancel()
        copiedResetTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            self?.copiedRunesNotice = false
        }
    }

    public func updateLoadedWord(_ detail: EntryDetail?) {
        activeWordDetail = detail
        if let detail {
            activeToolbarTitle = AppFormatting.displayLemma(detail.lemma, label: detail.label)
        }
    }

    public func updateLoadedInscription(title: String, runes: String?) {
        activeInscriptionRunes = runes
        activeToolbarTitle = title
    }

    private func syncActiveMetadataForCurrentSection() {
        if !isViewingWord {
            activeWordDetail = nil
        }
        if case .inscription = currentDestination {
            // Keep inscription runes if already on an inscription
        } else {
            activeInscriptionRunes = nil
        }
        activeToolRunes = nil
        if selectedSection != .words {
            pendingFocusSearch = false
        }
        if selectedSection != .runes {
            activeShareImagePayload = nil
        }
        if currentDestination == nil {
            activeToolbarTitle = selectedSection.title
        }
    }

    private static func encodeVisibility(_ visibility: NavigationSplitViewVisibility) -> String {
        switch visibility {
        case .detailOnly: return "detailOnly"
        case .doubleColumn: return "doubleColumn"
        default: return "all"
        }
    }

    private static func decodeVisibility(_ raw: String) -> NavigationSplitViewVisibility {
        switch raw {
        case "detailOnly": return .detailOnly
        case "doubleColumn": return .doubleColumn
        default: return .all
        }
    }
}

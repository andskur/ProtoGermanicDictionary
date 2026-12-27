import AppKit
import SwiftUI
import WurdaDesign

public struct MacWordsJumpRequest: Equatable, Sendable {
    public let letter: String
    public let nonce: Int

    public init(letter: String, nonce: Int) {
        self.letter = letter
        self.nonce = nonce
    }
}

public struct MacWordsRevealRequest: Equatable, Sendable {
    public let entryID: String
    public let nonce: Int
    public let centered: Bool

    public init(entryID: String, nonce: Int, centered: Bool = false) {
        self.entryID = entryID
        self.nonce = nonce
        self.centered = centered
    }
}

/// AppKit `NSTableView` controller backing the native Mac A-to-Z words list.
/// Computes deterministic row heights so jumping to any letter lands cleanly at
/// the top edge after fast scrolling and under any kind filter.
@MainActor
public final class MacWordsTableController: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    public enum RowItem: Equatable, Sendable {
        case header(letter: String, title: String)
        case entry(WordIndex.Entry, letter: String, rowInSection: Int)
    }

    public let scrollView: NSScrollView
    public let tableView: MacWordsNSTableView

    public private(set) var rows: [RowItem] = []
    public private(set) var sections: [WordIndexBrowsing.LetterSection] = []
    public private(set) var headerRowByLetter: [String: Int] = [:]
    public private(set) var rowByEntryID: [String: Int] = [:]
    public private(set) var filterKey: String = ""
    public private(set) var selectedEntryID: String?
    public private(set) var keyboardFocusedEntryID: String?

    public var lastHandledJumpNonce: Int = -1
    public var lastHandledRevealNonce: Int = -1

    public var onVisibleLetterChange: (String) -> Void
    public var onSelectEntry: (WordIndex.Entry) -> Void
    public var onMoveFocus: (Int) -> Void
    public var onOpenFocused: () -> Void

    private var lastReportedLetter: String = ""
    private var lastTotalEntryCount: Int = 0
    private var isProgrammaticScroll = false
    private nonisolated(unsafe) var boundsObserver: NSObjectProtocol?
    private nonisolated(unsafe) var frameObserver: NSObjectProtocol?
    private var lastMeasuredWidth: CGFloat = 0
    private var cachedBucketWidth: CGFloat = 0
    private var cachedRowHeights: [Int: CGFloat] = [:]
    private var pendingReveal: (entryID: String, centered: Bool)?
    private var autoScrollAnchor: (entryID: String, centered: Bool)?

    private static let columnID = NSUserInterfaceItemIdentifier("WordColumn")
    private static let headerCellID = NSUserInterfaceItemIdentifier("MacLetterHeaderCell")
    private static let wordCellID = NSUserInterfaceItemIdentifier("MacWordRowCell")

    public init(
        onVisibleLetterChange: @escaping (String) -> Void,
        onSelectEntry: @escaping (WordIndex.Entry) -> Void,
        onMoveFocus: @escaping (Int) -> Void = { _ in },
        onOpenFocused: @escaping () -> Void = {}
    ) {
        self.scrollView = NSScrollView(frame: .zero)
        self.tableView = MacWordsNSTableView(frame: .zero)
        self.onVisibleLetterChange = onVisibleLetterChange
        self.onSelectEntry = onSelectEntry
        self.onMoveFocus = onMoveFocus
        self.onOpenFocused = onOpenFocused
        super.init()

        WurdaFonts.registerAll()

        let column = NSTableColumn(identifier: Self.columnID)
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.intercellSpacing = NSSize(width: 0, height: 0)
        tableView.backgroundColor = MacWordsPalette.bgPage
        tableView.selectionHighlightStyle = .none
        tableView.focusRingType = .none
        tableView.allowsEmptySelection = true
        tableView.usesAutomaticRowHeights = false
        tableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        tableView.style = .plain
        tableView.setAccessibilityIdentifier("mac-words-table-view")
        tableView.dataSource = self
        tableView.delegate = self

        tableView.onArrowKey = { [weak self] delta in
            self?.onMoveFocus(delta)
        }
        tableView.onReturnKey = { [weak self] in
            self?.onOpenFocused()
        }

        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = false
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = true
        scrollView.backgroundColor = MacWordsPalette.bgPage
        scrollView.contentView.drawsBackground = true
        scrollView.contentView.backgroundColor = MacWordsPalette.bgPage
        scrollView.contentView.postsBoundsChangedNotifications = true
        scrollView.contentView.postsFrameChangedNotifications = true
        scrollView.borderType = .noBorder

        boundsObserver = NotificationCenter.default.addObserver(
            forName: NSView.boundsDidChangeNotification,
            object: scrollView.contentView,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.reportActiveLetterFromScrollPosition()
            }
        }

        frameObserver = NotificationCenter.default.addObserver(
            forName: NSView.frameDidChangeNotification,
            object: scrollView.contentView,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleWidthChangeIfNeeded()
            }
        }
    }

    deinit {
        if let boundsObserver {
            NotificationCenter.default.removeObserver(boundsObserver)
        }
        if let frameObserver {
            NotificationCenter.default.removeObserver(frameObserver)
        }
    }

    public func updateData(
        sections newSections: [WordIndexBrowsing.LetterSection],
        filterKey newFilterKey: String
    ) {
        let newTotalCount = newSections.reduce(0) { $0 + $1.entries.count }
        let filterChanged = newFilterKey != filterKey
        let structureChanged = filterChanged
            || newSections.count != sections.count
            || newTotalCount != lastTotalEntryCount

        guard structureChanged else { return }

        let wasEmpty = rows.isEmpty
        sections = newSections
        filterKey = newFilterKey
        lastTotalEntryCount = newTotalCount

        var flattened: [RowItem] = []
        flattened.reserveCapacity(newSections.count + newTotalCount)
        var headerMap: [String: Int] = [:]
        var entryMap: [String: Int] = [:]

        for section in newSections {
            headerMap[section.letter] = flattened.count
            flattened.append(.header(letter: section.letter, title: section.displayTitle))
            for (idx, entry) in section.entries.enumerated() {
                entryMap[entry.id] = flattened.count
                flattened.append(.entry(entry, letter: section.letter, rowInSection: idx))
            }
        }

        rows = flattened
        headerRowByLetter = headerMap
        rowByEntryID = entryMap
        cachedRowHeights.removeAll(keepingCapacity: true)
        lastMeasuredWidth = max(180, scrollView.contentView.bounds.width)

        tableView.reloadData()
        tableView.noteHeightOfRows(withIndexesChanged: IndexSet(integersIn: 0..<max(0, rows.count)))

        if filterChanged || wasEmpty {
            isProgrammaticScroll = true
            scrollView.contentView.scroll(to: NSPoint(x: 0, y: 0))
            scrollView.reflectScrolledClipView(scrollView.contentView)
            isProgrammaticScroll = false
            if let first = newSections.first?.letter {
                reportVisibleLetter(first)
            }
        } else {
            reportActiveLetterFromScrollPosition()
        }
    }

    public func updateSelection(
        selectedEntryID newSelectedID: String?,
        keyboardFocusedEntryID newFocusedID: String?
    ) {
        let changed = newSelectedID != selectedEntryID || newFocusedID != keyboardFocusedEntryID
        guard changed else { return }
        selectedEntryID = newSelectedID
        keyboardFocusedEntryID = newFocusedID

        // Update visible cell views in place without reloading or moving the list.
        let visibleRows = tableView.rows(in: scrollView.contentView.bounds)
        guard visibleRows.location != NSNotFound, visibleRows.length > 0 else { return }
        for row in visibleRows.location..<(visibleRows.location + visibleRows.length) {
            guard rows.indices.contains(row),
                  case .entry(let entry, _, _) = rows[row],
                  let cell = tableView.view(atColumn: 0, row: row, makeIfNecessary: false) as? MacWordRowCellView else {
                continue
            }
            cell.applyState(
                isSelected: entry.id == selectedEntryID,
                isKeyboardFocused: entry.id == keyboardFocusedEntryID
            )
        }
    }

    public func jumpToLetter(_ letter: String) {
        guard let headerRow = headerRowByLetter[letter], rows.indices.contains(headerRow) else {
            return
        }

        autoScrollAnchor = nil
        pendingReveal = nil
        isProgrammaticScroll = true
        defer { isProgrammaticScroll = false }

        syncRowHeightCacheToCurrentWidth()
        let clipView = scrollView.contentView
        for _ in 0..<6 {
            tableView.layoutSubtreeIfNeeded()
            let headerRect = tableView.rect(ofRow: headerRow)
            let maxScrollY = max(0, tableView.bounds.height - clipView.bounds.height)
            let targetY = min(max(0, headerRect.minY), maxScrollY)
            clipView.scroll(to: NSPoint(x: 0, y: targetY))
            scrollView.reflectScrolledClipView(clipView)
            tableView.layoutSubtreeIfNeeded()
            let settledRect = tableView.rect(ofRow: headerRow)
            if abs(settledRect.minY - clipView.bounds.minY) < 2.0 || targetY == 0 || targetY == maxScrollY {
                break
            }
        }

        reportVisibleLetter(letter)
    }

    public func revealEntryIfNeeded(_ entryID: String) {
        revealEntry(entryID, centered: false)
    }

    public func revealEntry(_ entryID: String, centered: Bool) {
        guard let row = rowByEntryID[entryID], rows.indices.contains(row) else { return }
        autoScrollAnchor = (entryID: entryID, centered: centered)
        let clipView = scrollView.contentView
        guard clipView.bounds.height > 0, clipView.bounds.width > 0 else {
            pendingReveal = (entryID: entryID, centered: centered)
            return
        }
        pendingReveal = nil
        syncRowHeightCacheToCurrentWidth()
        tableView.layoutSubtreeIfNeeded()
        let initialRect = tableView.rect(ofRow: row)
        let visible = clipView.bounds

        if !centered && initialRect.minY >= visible.minY && initialRect.maxY <= visible.maxY {
            refreshVisibleSelectionState()
            return
        }

        isProgrammaticScroll = true
        defer { isProgrammaticScroll = false }

        if centered {
            // Materialize rows near the target first, then converge so NSTableView's
            // internal height estimation settles on the exact row coordinates.
            tableView.scrollRowToVisible(row)
            scrollView.reflectScrolledClipView(clipView)
            for _ in 0..<6 {
                tableView.layoutSubtreeIfNeeded()
                let rowRect = tableView.rect(ofRow: row)
                let maxScrollY = max(0, tableView.bounds.height - clipView.bounds.height)
                let targetY = min(max(0, rowRect.midY - clipView.bounds.height / 2), maxScrollY)
                clipView.scroll(to: NSPoint(x: 0, y: targetY))
                scrollView.reflectScrolledClipView(clipView)
                tableView.layoutSubtreeIfNeeded()
                let settledRect = tableView.rect(ofRow: row)
                if abs(settledRect.midY - clipView.bounds.midY) < 2.0 || targetY == 0 || targetY == maxScrollY {
                    break
                }
            }
        } else {
            tableView.scrollRowToVisible(row)
            scrollView.reflectScrolledClipView(clipView)
        }

        refreshVisibleSelectionState()
        if let letter = sectionLetter(forRow: row) {
            reportVisibleLetter(letter)
        } else {
            reportActiveLetterFromScrollPosition()
        }
    }

    private func refreshVisibleSelectionState() {
        let visibleRows = tableView.rows(in: scrollView.contentView.bounds)
        guard visibleRows.location != NSNotFound, visibleRows.length > 0 else { return }
        for row in visibleRows.location..<(visibleRows.location + visibleRows.length) {
            guard rows.indices.contains(row),
                  case .entry(let entry, _, _) = rows[row],
                  let cell = tableView.view(atColumn: 0, row: row, makeIfNecessary: false) as? MacWordRowCellView else {
                continue
            }
            cell.applyState(
                isSelected: entry.id == selectedEntryID,
                isKeyboardFocused: entry.id == keyboardFocusedEntryID
            )
        }
    }

    private func currentBucketWidth() -> CGFloat {
        let width = max(180, scrollView.contentView.bounds.width > 0 ? scrollView.contentView.bounds.width : 280)
        return (width / 4.0).rounded() * 4.0
    }

    private func syncRowHeightCacheToCurrentWidth() {
        let bucket = currentBucketWidth()
        guard bucket != cachedBucketWidth else { return }
        cachedBucketWidth = bucket
        lastMeasuredWidth = bucket
        cachedRowHeights.removeAll(keepingCapacity: true)
        if !rows.isEmpty {
            tableView.noteHeightOfRows(withIndexesChanged: IndexSet(integersIn: 0..<rows.count))
        }
    }

    private func sectionLetter(forRow row: Int) -> String? {
        guard rows.indices.contains(row) else { return nil }
        switch rows[row] {
        case .header(let letter, _): return letter
        case .entry(_, let letter, _): return letter
        }
    }

    private func handleWidthChangeIfNeeded() {
        let bucket = currentBucketWidth()
        if bucket != cachedBucketWidth {
            cachedBucketWidth = bucket
            lastMeasuredWidth = bucket
            cachedRowHeights.removeAll(keepingCapacity: true)
            if !rows.isEmpty {
                tableView.noteHeightOfRows(withIndexesChanged: IndexSet(integersIn: 0..<rows.count))
            }
        }
        if let anchor = pendingReveal ?? autoScrollAnchor, scrollView.contentView.bounds.height > 0 {
            revealEntry(anchor.entryID, centered: anchor.centered)
        }
    }

    private func reportActiveLetterFromScrollPosition() {
        guard !isProgrammaticScroll, !rows.isEmpty else { return }
        autoScrollAnchor = nil
        let topPoint = NSPoint(x: 16, y: scrollView.contentView.bounds.minY + 4)
        let row = max(0, min(rows.count - 1, tableView.row(at: topPoint)))
        let letter: String
        switch rows[row] {
        case .header(let l, _): letter = l
        case .entry(_, let l, _): letter = l
        }
        reportVisibleLetter(letter)
    }

    private func reportVisibleLetter(_ letter: String) {
        guard letter != lastReportedLetter else { return }
        lastReportedLetter = letter
        let callback = onVisibleLetterChange
        Task { @MainActor in
            callback(letter)
        }
    }

    // MARK: NSTableViewDataSource

    public func numberOfRows(in tableView: NSTableView) -> Int {
        rows.count
    }

    // MARK: NSTableViewDelegate

    public func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        guard rows.indices.contains(row) else { return 44 }
        switch rows[row] {
        case .header:
            return 28
        case .entry(let entry, _, _):
            let bucketWidth = currentBucketWidth()
            if cachedBucketWidth == 0 {
                cachedBucketWidth = bucketWidth
            }
            if let cached = cachedRowHeights[row], bucketWidth == cachedBucketWidth {
                return cached
            }
            let measured = MacWordRowCellView.measuredHeight(for: entry, width: bucketWidth)
            if bucketWidth == cachedBucketWidth {
                cachedRowHeights[row] = measured
            }
            return measured
        }
    }

    public func tableView(_ tableView: NSTableView, isGroupRow row: Int) -> Bool {
        false
    }

    public func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
        guard rows.indices.contains(row) else { return false }
        if case .entry = rows[row] {
            return true
        }
        return false
    }

    public func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard rows.indices.contains(row) else { return nil }
        switch rows[row] {
        case .header(let letter, let title):
            let cell = (tableView.makeView(withIdentifier: Self.headerCellID, owner: self) as? MacLetterHeaderCellView)
                ?? MacLetterHeaderCellView(identifier: Self.headerCellID)
            cell.configure(letter: letter, title: title)
            return cell

        case .entry(let entry, let letter, let rowInSection):
            let cell = (tableView.makeView(withIdentifier: Self.wordCellID, owner: self) as? MacWordRowCellView)
                ?? MacWordRowCellView(identifier: Self.wordCellID)
            cell.configure(
                entry: entry,
                letter: letter,
                row: rowInSection,
                isSelected: entry.id == selectedEntryID,
                isKeyboardFocused: entry.id == keyboardFocusedEntryID
            )
            return cell
        }
    }

    public func tableViewSelectionDidChange(_ notification: Notification) {
        let row = tableView.selectedRow
        guard rows.indices.contains(row), case .entry(let entry, _, _) = rows[row] else {
            return
        }
        tableView.deselectRow(row)
        autoScrollAnchor = nil
        pendingReveal = nil
        updateSelection(selectedEntryID: entry.id, keyboardFocusedEntryID: entry.id)
        onSelectEntry(entry)
    }
}

public struct MacWordsTableView: NSViewRepresentable {
    public let sections: [WordIndexBrowsing.LetterSection]
    public let filterKey: String
    public let jumpRequest: MacWordsJumpRequest?
    public let selectedEntryID: String?
    public let keyboardFocusedEntryID: String?
    public let revealEntryRequest: MacWordsRevealRequest?
    public let onVisibleLetterChange: (String) -> Void
    public let onSelectEntry: (WordIndex.Entry) -> Void
    public let onMoveFocus: (Int) -> Void
    public let onOpenFocused: () -> Void

    public init(
        sections: [WordIndexBrowsing.LetterSection],
        filterKey: String,
        jumpRequest: MacWordsJumpRequest?,
        selectedEntryID: String?,
        keyboardFocusedEntryID: String?,
        revealEntryRequest: MacWordsRevealRequest?,
        onVisibleLetterChange: @escaping (String) -> Void,
        onSelectEntry: @escaping (WordIndex.Entry) -> Void,
        onMoveFocus: @escaping (Int) -> Void,
        onOpenFocused: @escaping () -> Void
    ) {
        self.sections = sections
        self.filterKey = filterKey
        self.jumpRequest = jumpRequest
        self.selectedEntryID = selectedEntryID
        self.keyboardFocusedEntryID = keyboardFocusedEntryID
        self.revealEntryRequest = revealEntryRequest
        self.onVisibleLetterChange = onVisibleLetterChange
        self.onSelectEntry = onSelectEntry
        self.onMoveFocus = onMoveFocus
        self.onOpenFocused = onOpenFocused
    }

    public func makeCoordinator() -> MacWordsTableController {
        MacWordsTableController(
            onVisibleLetterChange: onVisibleLetterChange,
            onSelectEntry: onSelectEntry,
            onMoveFocus: onMoveFocus,
            onOpenFocused: onOpenFocused
        )
    }

    public func makeNSView(context: Context) -> NSScrollView {
        let controller = context.coordinator
        controller.updateData(sections: sections, filterKey: filterKey)
        controller.updateSelection(selectedEntryID: selectedEntryID, keyboardFocusedEntryID: keyboardFocusedEntryID)
        if let revealEntryRequest, revealEntryRequest.nonce != controller.lastHandledRevealNonce {
            controller.lastHandledRevealNonce = revealEntryRequest.nonce
            controller.revealEntry(revealEntryRequest.entryID, centered: revealEntryRequest.centered)
        }
        return controller.scrollView
    }

    public func updateNSView(_ nsView: NSScrollView, context: Context) {
        let controller = context.coordinator
        controller.onVisibleLetterChange = onVisibleLetterChange
        controller.onSelectEntry = onSelectEntry
        controller.onMoveFocus = onMoveFocus
        controller.onOpenFocused = onOpenFocused
        controller.updateData(sections: sections, filterKey: filterKey)
        controller.updateSelection(selectedEntryID: selectedEntryID, keyboardFocusedEntryID: keyboardFocusedEntryID)

        if let jumpRequest, jumpRequest.nonce != controller.lastHandledJumpNonce {
            controller.lastHandledJumpNonce = jumpRequest.nonce
            controller.jumpToLetter(jumpRequest.letter)
        }
        if let revealEntryRequest, revealEntryRequest.nonce != controller.lastHandledRevealNonce {
            controller.lastHandledRevealNonce = revealEntryRequest.nonce
            controller.revealEntry(revealEntryRequest.entryID, centered: revealEntryRequest.centered)
        }
    }
}

public final class MacWordsNSTableView: NSTableView {
    var onArrowKey: ((Int) -> Void)?
    var onReturnKey: (() -> Void)?

    public override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 125: // Down arrow
            onArrowKey?(1)
        case 126: // Up arrow
            onArrowKey?(-1)
        case 36, 76: // Return / Enter
            onReturnKey?()
        default:
            super.keyDown(with: event)
        }
    }
}

private enum MacWordsPalette {
    static let bgPage = color(WurdaColorTokens.bgPage)
    static let bgHover = color(WurdaColorTokens.bgHover)
    static let textPrimary = color(WurdaColorTokens.textPrimary)
    static let textSecondary = color(WurdaColorTokens.textSecondary)
    static let textMuted = color(WurdaColorTokens.textMuted)
    static let attestedBg = color(WurdaColorTokens.labelAttestedBg)
    static let attestedFg = color(WurdaColorTokens.labelAttestedFg)
    static let focus = color(WurdaColorTokens.focus)

    private static func color(_ spec: WurdaColorTokenSpec) -> NSColor {
        NSColor(named: spec.assetName, bundle: WurdaColor.bundle) ?? .windowBackgroundColor
    }
}

private final class MacLetterHeaderCellView: NSTableCellView {
    private let titleLabel = NSTextField(labelWithString: "")

    init(identifier: NSUserInterfaceItemIdentifier) {
        super.init(frame: .zero)
        self.identifier = identifier
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor

        let font = NSFont(name: WurdaFonts.interSemiBold.postScriptName, size: 11)
            ?? .systemFont(ofSize: 11, weight: .semibold)
        titleLabel.font = font
        titleLabel.textColor = MacWordsPalette.textMuted
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(letter: String, title: String) {
        let font = NSFont(name: WurdaFonts.interSemiBold.postScriptName, size: 11)
            ?? .systemFont(ofSize: 11, weight: .semibold)
        titleLabel.attributedStringValue = NSAttributedString(
            string: title,
            attributes: [
                .font: font,
                .foregroundColor: MacWordsPalette.textMuted,
                .kern: 0.66,
            ]
        )
        setAccessibilityLabel(title)
        setAccessibilityIdentifier("mac-section-header-\(letter)")
    }
}

private final class MacWordRowCellView: NSTableCellView {
    private let pillBackground = NSView()
    private let focusRing = NSView()
    private let lemmaLabel = NSTextField(wrappingLabelWithString: "")
    private let glossLabel = NSTextField(wrappingLabelWithString: "")
    private let attestedContainer = NSView()
    private let attestedLabel = NSTextField(labelWithString: "attested")

    private var isSelectedState = false
    private var isFocusedState = false
    private var isHovered = false
    private var trackingArea: NSTrackingArea?

    private static let lemmaFont: NSFont = {
        WurdaFonts.registerAll()
        return NSFont(name: WurdaFonts.sourceSerifSemibold.postScriptName, size: 16)
            ?? .systemFont(ofSize: 16, weight: .semibold)
    }()

    private static let glossFont: NSFont = {
        WurdaFonts.registerAll()
        return NSFont(name: WurdaFonts.interRegular.postScriptName, size: 12.5)
            ?? .systemFont(ofSize: 12.5, weight: .regular)
    }()

    private static let badgeFont: NSFont = {
        WurdaFonts.registerAll()
        return NSFont(name: WurdaFonts.interSemiBold.postScriptName, size: 10.5)
            ?? .systemFont(ofSize: 10.5, weight: .semibold)
    }()

    static func measuredHeight(for entry: WordIndex.Entry, width: CGFloat) -> CGFloat {
        let badgeReserve: CGFloat = entry.attested ? 68 : 0
        let lemmaWidth = max(80, width - 28 - badgeReserve)
        let glossWidth = max(80, width - 28)

        let lemmaText = WurdaTypography.lemmaDisplayString(
            AppFormatting.displayLemma(entry.lemma, attested: entry.attested)
        )
        let lemmaRect = (lemmaText as NSString).boundingRect(
            with: NSSize(width: lemmaWidth, height: 120),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: lemmaFont]
        )
        let lemmaHeight = ceil(lemmaRect.height)

        let glossHeight: CGFloat
        if entry.gloss.isEmpty {
            glossHeight = 0
        } else {
            let lineHeight = ceil(glossFont.ascender - glossFont.descender + glossFont.leading)
            let glossRect = (entry.gloss as NSString).boundingRect(
                with: NSSize(width: glossWidth, height: lineHeight * 2 + 4),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: glossFont]
            )
            glossHeight = min(ceil(glossRect.height), lineHeight * 2)
        }

        let spacing: CGFloat = entry.gloss.isEmpty ? 0 : 2
        return max(44, 16 + lemmaHeight + spacing + glossHeight)
    }

    init(identifier: NSUserInterfaceItemIdentifier) {
        super.init(frame: .zero)
        self.identifier = identifier
        wantsLayer = true

        pillBackground.wantsLayer = true
        pillBackground.layer?.cornerRadius = WurdaRadius.control
        pillBackground.layer?.cornerCurve = .continuous
        pillBackground.translatesAutoresizingMaskIntoConstraints = false
        addSubview(pillBackground)

        focusRing.wantsLayer = true
        focusRing.layer?.cornerRadius = WurdaRadius.control
        focusRing.layer?.cornerCurve = .continuous
        focusRing.layer?.borderWidth = 1.5
        focusRing.translatesAutoresizingMaskIntoConstraints = false
        addSubview(focusRing)

        lemmaLabel.font = Self.lemmaFont
        lemmaLabel.textColor = MacWordsPalette.textPrimary
        lemmaLabel.maximumNumberOfLines = 2
        lemmaLabel.lineBreakMode = .byTruncatingTail
        lemmaLabel.isEditable = false
        lemmaLabel.isSelectable = false
        lemmaLabel.drawsBackground = false
        lemmaLabel.isBordered = false

        glossLabel.font = Self.glossFont
        glossLabel.textColor = MacWordsPalette.textSecondary
        glossLabel.maximumNumberOfLines = 2
        glossLabel.lineBreakMode = .byTruncatingTail
        glossLabel.isEditable = false
        glossLabel.isSelectable = false
        glossLabel.drawsBackground = false
        glossLabel.isBordered = false

        attestedContainer.wantsLayer = true
        attestedContainer.layer?.cornerRadius = 9
        attestedContainer.layer?.cornerCurve = .continuous
        attestedContainer.translatesAutoresizingMaskIntoConstraints = false
        attestedContainer.setContentHuggingPriority(.required, for: .horizontal)
        attestedContainer.setContentCompressionResistancePriority(.required, for: .horizontal)

        attestedLabel.font = Self.badgeFont
        attestedLabel.textColor = MacWordsPalette.attestedFg
        attestedLabel.translatesAutoresizingMaskIntoConstraints = false
        attestedContainer.addSubview(attestedLabel)

        let topRow = NSStackView(views: [lemmaLabel, attestedContainer])
        topRow.orientation = .horizontal
        topRow.alignment = .centerY
        topRow.spacing = 6

        let stack = NSStackView(views: [topRow, glossLabel])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            pillBackground.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            pillBackground.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            pillBackground.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            pillBackground.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),

            focusRing.leadingAnchor.constraint(equalTo: pillBackground.leadingAnchor),
            focusRing.trailingAnchor.constraint(equalTo: pillBackground.trailingAnchor),
            focusRing.topAnchor.constraint(equalTo: pillBackground.topAnchor),
            focusRing.bottomAnchor.constraint(equalTo: pillBackground.bottomAnchor),

            attestedLabel.leadingAnchor.constraint(equalTo: attestedContainer.leadingAnchor, constant: 7),
            attestedLabel.trailingAnchor.constraint(equalTo: attestedContainer.trailingAnchor, constant: -7),
            attestedLabel.topAnchor.constraint(equalTo: attestedContainer.topAnchor, constant: 2),
            attestedLabel.bottomAnchor.constraint(equalTo: attestedContainer.bottomAnchor, constant: -2),

            topRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        refreshColors()
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        refreshColors()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshColors()
    }

    func configure(
        entry: WordIndex.Entry,
        letter: String,
        row: Int,
        isSelected: Bool,
        isKeyboardFocused: Bool
    ) {
        let displayLemma = AppFormatting.displayLemma(entry.lemma, attested: entry.attested)
        lemmaLabel.stringValue = WurdaTypography.lemmaDisplayString(displayLemma)
        glossLabel.stringValue = entry.gloss
        glossLabel.isHidden = entry.gloss.isEmpty
        attestedContainer.isHidden = !entry.attested

        applyState(isSelected: isSelected, isKeyboardFocused: isKeyboardFocused)
        setAccessibilityLabel(entry.gloss.isEmpty ? displayLemma : "\(displayLemma), \(entry.gloss)")
        setAccessibilityIdentifier("mac-word-row-\(letter)-\(row)")
    }

    func applyState(isSelected: Bool, isKeyboardFocused: Bool) {
        isSelectedState = isSelected
        isFocusedState = isKeyboardFocused
        refreshColors()
    }

    private func refreshColors() {
        let appearance = effectiveAppearance
        appearance.performAsCurrentDrawingAppearance {
            if isSelectedState {
                pillBackground.layer?.backgroundColor = MacWordsPalette.bgHover.cgColor
            } else if isHovered {
                pillBackground.layer?.backgroundColor = MacWordsPalette.bgHover.withAlphaComponent(0.55).cgColor
            } else {
                pillBackground.layer?.backgroundColor = NSColor.clear.cgColor
            }
            attestedContainer.layer?.backgroundColor = MacWordsPalette.attestedBg.cgColor
            attestedLabel.textColor = MacWordsPalette.attestedFg
            focusRing.layer?.borderColor = (isFocusedState && !isSelectedState)
                ? MacWordsPalette.focus.cgColor
                : NSColor.clear.cgColor
        }
    }
}

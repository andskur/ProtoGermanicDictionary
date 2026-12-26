import SwiftUI
import UIKit
import WurdaDesign

public struct WordsJumpRequest: Equatable, Sendable {
    public let letter: String
    public let nonce: Int

    public init(letter: String, nonce: Int) {
        self.letter = letter
        self.nonce = nonce
    }
}

public struct WordsRevealRequest: Equatable, Sendable {
    public let entryID: String
    public let nonce: Int

    public init(entryID: String, nonce: Int) {
        self.entryID = entryID
        self.nonce = nonce
    }
}

public struct WordsScrollAnchor: Equatable, Sendable {
    public let entryID: String
    public let topOffset: CGFloat

    public init(entryID: String, topOffset: CGFloat) {
        self.entryID = entryID
        self.topOffset = topOffset
    }
}

/// Non-observable scroll position store so scrolling never triggers SwiftUI re-renders.
@MainActor
public final class WordsScrollStore {
    public var anchor: WordsScrollAnchor?
    public init() {}
}

/// UIKit `UITableView` wrapper backing the A-to-Z words list so jumping to any letter
/// (including `Þ` and `-`, under every filter and Dynamic Type size) lands deterministically
/// with the letter header aligned at the top edge below the pinned search bar.
public struct WordsTableView: UIViewRepresentable {
    public let sections: [WordIndexBrowsing.LetterSection]
    public let filterKey: String
    public let jumpRequest: WordsJumpRequest?
    public let selectedEntryID: String?
    public let keyboardFocusedEntryID: String?
    public let showsSelectionHighlight: Bool
    public let scrollStore: WordsScrollStore?
    public let revealEntryRequest: WordsRevealRequest?
    public let onVisibleLetterChange: (String) -> Void
    public let onSelectEntry: (WordIndex.Entry) -> Void

    public init(
        sections: [WordIndexBrowsing.LetterSection],
        filterKey: String,
        jumpRequest: WordsJumpRequest?,
        selectedEntryID: String? = nil,
        keyboardFocusedEntryID: String? = nil,
        showsSelectionHighlight: Bool = false,
        scrollStore: WordsScrollStore? = nil,
        revealEntryRequest: WordsRevealRequest? = nil,
        onVisibleLetterChange: @escaping (String) -> Void,
        onSelectEntry: @escaping (WordIndex.Entry) -> Void
    ) {
        self.sections = sections
        self.filterKey = filterKey
        self.jumpRequest = jumpRequest
        self.selectedEntryID = selectedEntryID
        self.keyboardFocusedEntryID = keyboardFocusedEntryID
        self.showsSelectionHighlight = showsSelectionHighlight
        self.scrollStore = scrollStore
        self.revealEntryRequest = revealEntryRequest
        self.onVisibleLetterChange = onVisibleLetterChange
        self.onSelectEntry = onSelectEntry
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(
            scrollStore: scrollStore,
            onVisibleLetterChange: onVisibleLetterChange,
            onSelectEntry: onSelectEntry
        )
    }

    public func makeUIView(context: Context) -> UITableView {
        WurdaFonts.registerAll()
        let tableView = WordsUITableView(frame: .zero, style: .plain)
        tableView.backgroundColor = WordsUIKitPalette.bgPage
        tableView.separatorStyle = showsSelectionHighlight ? .none : .singleLine
        tableView.separatorColor = WordsUIKitPalette.border
        tableView.separatorInset = UIEdgeInsets(top: 0, left: WurdaSpace.s4, bottom: 0, right: 0)
        tableView.sectionHeaderTopPadding = 0
        tableView.keyboardDismissMode = .onDrag
        tableView.showsVerticalScrollIndicator = false
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = UIFontMetrics(forTextStyle: .title3).scaledValue(for: 64)
        tableView.sectionHeaderHeight = UITableView.automaticDimension
        tableView.estimatedSectionHeaderHeight = UIFontMetrics(forTextStyle: .footnote).scaledValue(for: 34)
        tableView.contentInset = UIEdgeInsets(top: 0, left: 0, bottom: WurdaSpace.s6, right: 0)
        tableView.tableFooterView = UIView(frame: .zero)
        tableView.accessibilityIdentifier = "words-table-view"
        tableView.register(WordRowCell.self, forCellReuseIdentifier: WordRowCell.reuseIdentifier)
        tableView.register(LetterHeaderView.self, forHeaderFooterViewReuseIdentifier: LetterHeaderView.reuseIdentifier)
        tableView.dataSource = context.coordinator
        tableView.delegate = context.coordinator
        context.coordinator.tableView = tableView
        context.coordinator.selectedEntryID = selectedEntryID
        context.coordinator.keyboardFocusedEntryID = keyboardFocusedEntryID
        context.coordinator.showsSelectionHighlight = showsSelectionHighlight
        context.coordinator.updateData(
            sections: sections,
            filterKey: filterKey,
            in: tableView,
            fromSwiftUIUpdate: true
        )
        return tableView
    }

    public func updateUIView(_ tableView: UITableView, context: Context) {
        context.coordinator.scrollStore = scrollStore
        context.coordinator.onVisibleLetterChange = onVisibleLetterChange
        context.coordinator.onSelectEntry = onSelectEntry
        tableView.separatorStyle = showsSelectionHighlight ? .none : .singleLine
        context.coordinator.updateData(
            sections: sections,
            filterKey: filterKey,
            in: tableView,
            fromSwiftUIUpdate: true
        )
        context.coordinator.updateSelection(
            selectedEntryID: selectedEntryID,
            keyboardFocusedEntryID: keyboardFocusedEntryID,
            showsSelectionHighlight: showsSelectionHighlight,
            in: tableView
        )
        if let jumpRequest, jumpRequest.nonce != context.coordinator.lastHandledJumpNonce {
            context.coordinator.lastHandledJumpNonce = jumpRequest.nonce
            context.coordinator.jumpToLetter(jumpRequest.letter, in: tableView)
        }
        if let revealEntryRequest, revealEntryRequest.nonce != context.coordinator.lastHandledRevealNonce {
            context.coordinator.lastHandledRevealNonce = revealEntryRequest.nonce
            context.coordinator.revealEntryIfNeeded(revealEntryRequest.entryID, in: tableView)
        }
    }

    @MainActor
    public final class Coordinator: NSObject, UITableViewDataSource, UITableViewDelegate {
        weak var tableView: UITableView?
        var sections: [WordIndexBrowsing.LetterSection] = []
        var filterKey: String = ""
        var selectedEntryID: String?
        var keyboardFocusedEntryID: String?
        var showsSelectionHighlight = false
        var scrollStore: WordsScrollStore?
        var lastHandledJumpNonce: Int = -1
        var lastHandledRevealNonce: Int = -1
        var lastReportedLetter: String = ""
        var onVisibleLetterChange: (String) -> Void
        var onSelectEntry: (WordIndex.Entry) -> Void

        private var isProgrammaticJump = false
        private var lastTotalEntryCount = 0
        private var didAttemptAnchorRestore = false

        init(
            scrollStore: WordsScrollStore?,
            onVisibleLetterChange: @escaping (String) -> Void,
            onSelectEntry: @escaping (WordIndex.Entry) -> Void
        ) {
            self.scrollStore = scrollStore
            self.onVisibleLetterChange = onVisibleLetterChange
            self.onSelectEntry = onSelectEntry
        }

        func updateData(
            sections newSections: [WordIndexBrowsing.LetterSection],
            filterKey newFilterKey: String,
            in tableView: UITableView,
            fromSwiftUIUpdate: Bool = false
        ) {
            let newTotalCount = newSections.reduce(0) { $0 + $1.entries.count }
            let filterChanged = newFilterKey != filterKey
            let structureChanged = filterChanged
                || newSections.count != sections.count
                || newTotalCount != lastTotalEntryCount

            guard structureChanged else {
                attemptPendingAnchorRestore(in: tableView)
                return
            }

            let wasEmpty = sections.isEmpty
            sections = newSections
            filterKey = newFilterKey
            lastTotalEntryCount = newTotalCount

            tableView.reloadData()
            if tableView.bounds.height > 0 {
                tableView.layoutIfNeeded()
            }

            if filterChanged {
                didAttemptAnchorRestore = true
                isProgrammaticJump = true
                tableView.setContentOffset(CGPoint(x: 0, y: -tableView.adjustedContentInset.top), animated: false)
                if tableView.bounds.height > 0 {
                    tableView.layoutIfNeeded()
                }
                isProgrammaticJump = false

                if let firstLetter = newSections.first?.letter {
                    reportVisibleLetter(firstLetter, async: fromSwiftUIUpdate)
                }
            } else if wasEmpty {
                if !attemptPendingAnchorRestore(in: tableView) {
                    isProgrammaticJump = true
                    tableView.setContentOffset(CGPoint(x: 0, y: -tableView.adjustedContentInset.top), animated: false)
                    if tableView.bounds.height > 0 {
                        tableView.layoutIfNeeded()
                    }
                    isProgrammaticJump = false
                    if let firstLetter = newSections.first?.letter {
                        reportVisibleLetter(firstLetter, async: fromSwiftUIUpdate)
                    }
                }
            } else {
                updateActiveLetterFromScrollPosition(tableView, async: fromSwiftUIUpdate)
            }
        }

        @discardableResult
        private func attemptPendingAnchorRestore(in tableView: UITableView) -> Bool {
            guard !didAttemptAnchorRestore else { return true }
            guard let anchor = scrollStore?.anchor else {
                didAttemptAnchorRestore = true
                return false
            }
            guard tableView.bounds.height > 0, !sections.isEmpty else {
                // Defer until the table view receives its frame.
                return true
            }
            didAttemptAnchorRestore = true
            guard let indexPath = indexPath(forEntryID: anchor.entryID) else {
                return false
            }

            isProgrammaticJump = true
            defer { isProgrammaticJump = false }

            tableView.scrollToRow(at: indexPath, at: .top, animated: false)
            tableView.layoutIfNeeded()
            let rowRect = tableView.rectForRow(at: indexPath)
            let topInset = tableView.adjustedContentInset.top
            let bottomInset = tableView.adjustedContentInset.bottom
            let maxOffsetY = max(-topInset, tableView.contentSize.height - tableView.bounds.height + bottomInset)
            let targetY = min(max(-topInset, rowRect.minY - topInset - anchor.topOffset), maxOffsetY)
            tableView.setContentOffset(CGPoint(x: 0, y: targetY), animated: false)
            tableView.layoutIfNeeded()
            updateActiveLetterFromScrollPosition(tableView, async: true)
            return true
        }

        func updateSelection(
            selectedEntryID newSelectedID: String?,
            keyboardFocusedEntryID newFocusedID: String?,
            showsSelectionHighlight newShowsHighlight: Bool,
            in tableView: UITableView
        ) {
            let changed = newSelectedID != selectedEntryID
                || newFocusedID != keyboardFocusedEntryID
                || newShowsHighlight != showsSelectionHighlight
            guard changed else { return }

            selectedEntryID = newSelectedID
            keyboardFocusedEntryID = newFocusedID
            showsSelectionHighlight = newShowsHighlight

            for cell in tableView.visibleCells {
                guard let wordCell = cell as? WordRowCell,
                      let entryID = wordCell.entryID else { continue }
                let isSelected = showsSelectionHighlight && entryID == selectedEntryID
                let isFocused = showsSelectionHighlight && entryID == keyboardFocusedEntryID
                wordCell.applySelectionState(
                    isRowSelected: isSelected,
                    isKeyboardFocused: isFocused,
                    showsSelectionHighlight: showsSelectionHighlight
                )
            }
        }

        func jumpToLetter(_ letter: String, in tableView: UITableView) {
            guard let sectionIndex = sections.firstIndex(where: { $0.letter == letter }),
                  !sections[sectionIndex].entries.isEmpty else {
                return
            }

            isProgrammaticJump = true
            defer { isProgrammaticJump = false }

            // Align row 0 near the top first so UIKit realizes the target section's cells.
            tableView.scrollToRow(at: IndexPath(row: 0, section: sectionIndex), at: .top, animated: false)
            tableView.layoutIfNeeded()

            // Snap the section header's exact top edge flush with the top of the visible viewport.
            alignSectionHeaderToTop(sectionIndex: sectionIndex, in: tableView)
            // Re-run once more after dynamic row sizing settles during long jumps or large text.
            alignSectionHeaderToTop(sectionIndex: sectionIndex, in: tableView)

            recordScrollAnchor(in: tableView)
            reportVisibleLetter(letter, async: true)
        }

        func revealEntryIfNeeded(_ entryID: String, in tableView: UITableView) {
            guard let indexPath = indexPath(forEntryID: entryID) else { return }
            let rowRect = tableView.rectForRow(at: indexPath)
            let visibleTop = tableView.contentOffset.y + tableView.adjustedContentInset.top
            let visibleBottom = tableView.contentOffset.y + tableView.bounds.height - tableView.adjustedContentInset.bottom
            guard rowRect.minY < visibleTop || rowRect.maxY > visibleBottom else { return }

            isProgrammaticJump = true
            defer { isProgrammaticJump = false }
            tableView.scrollToRow(at: indexPath, at: .none, animated: false)
            tableView.layoutIfNeeded()
            recordScrollAnchor(in: tableView)
            updateActiveLetterFromScrollPosition(tableView, async: true)
        }

        private func indexPath(forEntryID entryID: String) -> IndexPath? {
            for (sectionIdx, section) in sections.enumerated() {
                if let rowIdx = section.entries.firstIndex(where: { $0.id == entryID }) {
                    return IndexPath(row: rowIdx, section: sectionIdx)
                }
            }
            return nil
        }

        private func alignSectionHeaderToTop(sectionIndex: Int, in tableView: UITableView) {
            let headerRect = tableView.rectForHeader(inSection: sectionIndex)
            let topInset = tableView.adjustedContentInset.top
            let bottomInset = tableView.adjustedContentInset.bottom
            let maxOffsetY = max(-topInset, tableView.contentSize.height - tableView.bounds.height + bottomInset)
            let targetY = min(max(-topInset, headerRect.minY - topInset), maxOffsetY)
            if abs(tableView.contentOffset.y - targetY) > 0.5 {
                tableView.setContentOffset(CGPoint(x: 0, y: targetY), animated: false)
                tableView.layoutIfNeeded()
            }
        }

        private func recordScrollAnchor(in tableView: UITableView) {
            guard let firstVisible = tableView.indexPathsForVisibleRows?.first,
                  sections.indices.contains(firstVisible.section),
                  sections[firstVisible.section].entries.indices.contains(firstVisible.row) else {
                return
            }
            let entry = sections[firstVisible.section].entries[firstVisible.row]
            let rowRect = tableView.rectForRow(at: firstVisible)
            let visibleTop = tableView.contentOffset.y + tableView.adjustedContentInset.top
            scrollStore?.anchor = WordsScrollAnchor(entryID: entry.id, topOffset: rowRect.minY - visibleTop)
        }

        private func reportVisibleLetter(_ letter: String, async: Bool = false) {
            guard letter != lastReportedLetter else { return }
            lastReportedLetter = letter
            if async {
                let callback = onVisibleLetterChange
                Task { @MainActor in
                    callback(letter)
                }
            } else {
                onVisibleLetterChange(letter)
            }
        }

        private func updateActiveLetterFromScrollPosition(_ tableView: UITableView, async: Bool = false) {
            guard !isProgrammaticJump, !sections.isEmpty else { return }
            let topEdge = tableView.contentOffset.y + tableView.adjustedContentInset.top
            if topEdge <= 1 {
                reportVisibleLetter(sections[0].letter, async: async)
                return
            }

            let sampleHeaderHeight = tableView.headerView(forSection: tableView.indexPathsForVisibleRows?.first?.section ?? 0)?.bounds.height ?? 34
            let probePoint = CGPoint(x: 24, y: topEdge + sampleHeaderHeight + 4)

            let sectionIndex: Int
            if let hitPath = tableView.indexPathForRow(at: probePoint) {
                sectionIndex = hitPath.section
            } else if let firstVisible = tableView.indexPathsForVisibleRows?.first {
                sectionIndex = firstVisible.section
            } else {
                return
            }

            guard sections.indices.contains(sectionIndex) else { return }
            reportVisibleLetter(sections[sectionIndex].letter, async: async)
        }

        // MARK: UITableViewDataSource

        public func numberOfSections(in tableView: UITableView) -> Int {
            sections.count
        }

        public func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
            sections[section].entries.count
        }

        public func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
            guard let cell = tableView.dequeueReusableCell(
                withIdentifier: WordRowCell.reuseIdentifier,
                for: indexPath
            ) as? WordRowCell else {
                return UITableViewCell()
            }
            let section = sections[indexPath.section]
            let entry = section.entries[indexPath.row]
            let isSelected = showsSelectionHighlight && entry.id == selectedEntryID
            let isFocused = showsSelectionHighlight && entry.id == keyboardFocusedEntryID
            cell.configure(
                entry: entry,
                letter: section.letter,
                row: indexPath.row,
                isRowSelected: isSelected,
                isKeyboardFocused: isFocused,
                showsSelectionHighlight: showsSelectionHighlight
            )
            return cell
        }

        // MARK: UITableViewDelegate

        public func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
            guard let header = tableView.dequeueReusableHeaderFooterView(
                withIdentifier: LetterHeaderView.reuseIdentifier
            ) as? LetterHeaderView else {
                return nil
            }
            let item = sections[section]
            header.configure(
                title: item.displayTitle,
                letter: item.letter,
                showsBottomSeparator: !showsSelectionHighlight
            )
            return header
        }

        public func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
            let entry = sections[indexPath.section].entries[indexPath.row]
            if showsSelectionHighlight {
                tableView.deselectRow(at: indexPath, animated: false)
                updateSelection(
                    selectedEntryID: entry.id,
                    keyboardFocusedEntryID: entry.id,
                    showsSelectionHighlight: true,
                    in: tableView
                )
            } else {
                tableView.deselectRow(at: indexPath, animated: true)
            }
            KeyboardDismissal.dismiss()
            onSelectEntry(entry)
        }

        public func scrollViewDidScroll(_ scrollView: UIScrollView) {
            guard let tableView = scrollView as? UITableView else { return }
            if !isProgrammaticJump {
                recordScrollAnchor(in: tableView)
            }
            updateActiveLetterFromScrollPosition(tableView)
        }
    }
}

// MARK: - UIKit Palette & Reusable Views

/// Keeps accessibility queries fast on a 5,764-row table by exposing visible section
/// headers and rows in visual order while supporting standard accessibility paging.
private final class WordsUITableView: UITableView {
    private var visibleAccessibilityElements: [Any] {
        let visibleRect = CGRect(
            x: 0,
            y: contentOffset.y + adjustedContentInset.top,
            width: bounds.width,
            height: max(0, bounds.height - adjustedContentInset.top - adjustedContentInset.bottom)
        )
        var items: [(minY: CGFloat, element: Any)] = []
        for section in 0..<numberOfSections {
            if let header = headerView(forSection: section),
               header.frame.intersects(visibleRect) {
                items.append((header.frame.minY, header))
            }
        }
        for cell in visibleCells where cell.frame.intersects(visibleRect) {
            items.append((cell.frame.minY, cell))
        }
        items.sort { $0.minY < $1.minY }
        return items.map(\.element)
    }

    override var isAccessibilityElement: Bool {
        get { false }
        set { super.isAccessibilityElement = newValue }
    }

    override var accessibilityElements: [Any]? {
        get { visibleAccessibilityElements }
        set { super.accessibilityElements = newValue }
    }

    override func accessibilityElementCount() -> Int {
        visibleAccessibilityElements.count
    }

    override func accessibilityElement(at index: Int) -> Any? {
        let items = visibleAccessibilityElements
        return items.indices.contains(index) ? items[index] : nil
    }

    override func index(ofAccessibilityElement element: Any) -> Int {
        let target = element as AnyObject
        return visibleAccessibilityElements.firstIndex { ($0 as AnyObject) === target } ?? NSNotFound
    }

    override func accessibilityScroll(_ direction: UIAccessibilityScrollDirection) -> Bool {
        let topInset = adjustedContentInset.top
        let bottomInset = adjustedContentInset.bottom
        let page = max(120, bounds.height - topInset - bottomInset - 44)
        let minOffsetY = -topInset
        let maxOffsetY = max(minOffsetY, contentSize.height - bounds.height + bottomInset)
        let currentY = contentOffset.y

        let nextY: CGFloat
        switch direction {
        case .down:
            nextY = min(maxOffsetY, currentY + page)
        case .up:
            nextY = max(minOffsetY, currentY - page)
        default:
            return false
        }

        guard abs(nextY - currentY) > 1 else { return false }
        setContentOffset(CGPoint(x: contentOffset.x, y: nextY), animated: true)
        UIAccessibility.post(notification: .pageScrolled, argument: nil)
        return true
    }
}

private enum WordsUIKitPalette {
    static let bgPage = color(WurdaColorTokens.bgPage)
    static let bgHover = color(WurdaColorTokens.bgHover)
    static let border = color(WurdaColorTokens.border)
    static let textPrimary = color(WurdaColorTokens.textPrimary)
    static let textSecondary = color(WurdaColorTokens.textSecondary)
    static let textMuted = color(WurdaColorTokens.textMuted)
    static let attestedBg = color(WurdaColorTokens.labelAttestedBg)
    static let attestedFg = color(WurdaColorTokens.labelAttestedFg)
    static let focus = color(WurdaColorTokens.focus)

    private static func color(_ spec: WurdaColorTokenSpec) -> UIColor {
        UIColor(named: spec.assetName, in: WurdaColor.bundle, compatibleWith: nil) ?? .systemBackground
    }
}

private final class WordRowCell: UITableViewCell, UIPointerInteractionDelegate {
    static let reuseIdentifier = "WordRowCell"

    private let selectionPillView = UIView()
    private let focusRingView = UIView()
    private let lemmaLabel = UILabel()
    private let glossLabel = UILabel()
    private let attestedPill = UILabel()
    private let attestedContainer = UIView()
    private var entryAttested = false
    private var showsPillMode = false
    private var isHovered = false
    private var isRowSelectedState = false
    private var isKeyboardFocusedState = false
    private(set) var entryID: String?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        backgroundColor = WordsUIKitPalette.bgPage
        contentView.backgroundColor = .clear

        let selectedBG = UIView()
        selectedBG.backgroundColor = WordsUIKitPalette.bgHover
        selectedBackgroundView = selectedBG

        selectionPillView.backgroundColor = WordsUIKitPalette.bgHover
        selectionPillView.layer.cornerRadius = WurdaRadius.control
        selectionPillView.layer.cornerCurve = .continuous
        selectionPillView.translatesAutoresizingMaskIntoConstraints = false
        selectionPillView.isHidden = true
        contentView.addSubview(selectionPillView)

        focusRingView.backgroundColor = .clear
        focusRingView.layer.cornerRadius = WurdaRadius.control
        focusRingView.layer.cornerCurve = .continuous
        focusRingView.layer.borderWidth = 1.5
        focusRingView.layer.borderColor = WordsUIKitPalette.focus.cgColor
        focusRingView.translatesAutoresizingMaskIntoConstraints = false
        focusRingView.isHidden = true
        contentView.addSubview(focusRingView)

        let lemmaBase = UIFont(name: WurdaFonts.sourceSerifSemibold.postScriptName, size: WurdaFontMetrics.lemmaListSize)
            ?? .preferredFont(forTextStyle: .title3)
        lemmaLabel.font = UIFontMetrics(forTextStyle: .title3).scaledFont(for: lemmaBase)
        lemmaLabel.adjustsFontForContentSizeCategory = true
        lemmaLabel.textColor = WordsUIKitPalette.textPrimary
        lemmaLabel.numberOfLines = 0

        let glossBase = UIFont(name: WurdaFonts.interRegular.postScriptName, size: WurdaFontMetrics.bodySize)
            ?? .preferredFont(forTextStyle: .body)
        glossLabel.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: glossBase)
        glossLabel.adjustsFontForContentSizeCategory = true
        glossLabel.textColor = WordsUIKitPalette.textSecondary
        glossLabel.numberOfLines = 2

        let badgeBase = UIFont(name: WurdaFonts.interSemiBold.postScriptName, size: WurdaFontMetrics.labelSize)
            ?? .preferredFont(forTextStyle: .caption2)
        attestedPill.font = UIFontMetrics(forTextStyle: .caption2).scaledFont(for: badgeBase)
        attestedPill.adjustsFontForContentSizeCategory = true
        attestedPill.textColor = WordsUIKitPalette.attestedFg
        attestedPill.text = "attested"
        attestedPill.translatesAutoresizingMaskIntoConstraints = false

        attestedContainer.backgroundColor = WordsUIKitPalette.attestedBg
        attestedContainer.layer.cornerRadius = 10
        attestedContainer.layer.cornerCurve = .continuous
        attestedContainer.translatesAutoresizingMaskIntoConstraints = false
        attestedContainer.addSubview(attestedPill)
        attestedContainer.setContentHuggingPriority(.required, for: .horizontal)
        attestedContainer.setContentCompressionResistancePriority(.required, for: .horizontal)
        attestedContainer.isHidden = true

        let headerRow = UIStackView(arrangedSubviews: [lemmaLabel, attestedContainer])
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = WurdaSpace.s2

        let stack = UIStackView(arrangedSubviews: [headerRow, glossLabel])
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)

        let minHeight = contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: WurdaLayout.minTouchTarget)
        minHeight.priority = .defaultHigh

        NSLayoutConstraint.activate([
            selectionPillView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 8),
            selectionPillView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -4),
            selectionPillView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 2),
            selectionPillView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -2),

            focusRingView.leadingAnchor.constraint(equalTo: selectionPillView.leadingAnchor),
            focusRingView.trailingAnchor.constraint(equalTo: selectionPillView.trailingAnchor),
            focusRingView.topAnchor.constraint(equalTo: selectionPillView.topAnchor),
            focusRingView.bottomAnchor.constraint(equalTo: selectionPillView.bottomAnchor),

            attestedPill.leadingAnchor.constraint(equalTo: attestedContainer.leadingAnchor, constant: 8),
            attestedPill.trailingAnchor.constraint(equalTo: attestedContainer.trailingAnchor, constant: -8),
            attestedPill.topAnchor.constraint(equalTo: attestedContainer.topAnchor, constant: 3),
            attestedPill.bottomAnchor.constraint(equalTo: attestedContainer.bottomAnchor, constant: -3),

            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: WurdaSpace.s4),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -WurdaSpace.s2),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: WurdaSpace.s2),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -WurdaSpace.s2),
            minHeight,
        ])

        if UIDevice.current.userInterfaceIdiom == .pad {
            contentView.addInteraction(UIPointerInteraction(delegate: self))
            let hover = UIHoverGestureRecognizer(target: self, action: #selector(handleHover(_:)))
            contentView.addGestureRecognizer(hover)
        }

        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
            self.focusRingView.layer.borderColor = WordsUIKitPalette.focus.resolvedColor(with: self.traitCollection).cgColor
        }
    }

    @objc private func handleHover(_ gesture: UIHoverGestureRecognizer) {
        switch gesture.state {
        case .began, .changed:
            isHovered = true
        default:
            isHovered = false
        }
        refreshHighlights()
    }

    func pointerInteraction(_ interaction: UIPointerInteraction, styleFor region: UIPointerRegion) -> UIPointerStyle? {
        guard showsPillMode else { return nil }
        let preview = UITargetedPreview(view: selectionPillView)
        return UIPointerStyle(effect: .highlight(preview))
    }

    func configure(
        entry: WordIndex.Entry,
        letter: String,
        row: Int,
        isRowSelected: Bool,
        isKeyboardFocused: Bool,
        showsSelectionHighlight: Bool
    ) {
        entryID = entry.id
        entryAttested = entry.attested
        let displayLemma = AppFormatting.displayLemma(entry.lemma, attested: entry.attested)
        lemmaLabel.text = WurdaTypography.lemmaDisplayString(displayLemma)
        glossLabel.text = entry.gloss
        glossLabel.isHidden = entry.gloss.isEmpty

        applySelectionState(
            isRowSelected: isRowSelected,
            isKeyboardFocused: isKeyboardFocused,
            showsSelectionHighlight: showsSelectionHighlight
        )

        isAccessibilityElement = true
        var traits: UIAccessibilityTraits = [.button]
        if isRowSelected {
            traits.insert(.selected)
        }
        accessibilityTraits = traits
        if entry.attested && showsSelectionHighlight {
            accessibilityLabel = entry.gloss.isEmpty ? "\(displayLemma), attested" : "\(displayLemma), \(entry.gloss), attested"
        } else {
            accessibilityLabel = entry.gloss.isEmpty ? displayLemma : "\(displayLemma), \(entry.gloss)"
        }
        accessibilityIdentifier = "word-row-\(letter)-\(row)"
    }

    func applySelectionState(
        isRowSelected: Bool,
        isKeyboardFocused: Bool,
        showsSelectionHighlight: Bool
    ) {
        showsPillMode = showsSelectionHighlight
        isRowSelectedState = isRowSelected
        isKeyboardFocusedState = isKeyboardFocused
        selectionStyle = showsSelectionHighlight ? .none : .default
        attestedContainer.isHidden = !(showsSelectionHighlight && entryAttested)
        focusRingView.layer.borderColor = WordsUIKitPalette.focus.resolvedColor(with: traitCollection).cgColor
        refreshHighlights()
    }

    private func refreshHighlights() {
        let showFill = showsPillMode && (isRowSelectedState || isHovered)
        selectionPillView.isHidden = !showFill
        selectionPillView.alpha = isRowSelectedState ? 1.0 : 0.6
        focusRingView.isHidden = !(showsPillMode && isKeyboardFocusedState && !isRowSelectedState)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        isHovered = false
        entryID = nil
        entryAttested = false
        selectionPillView.isHidden = true
        focusRingView.isHidden = true
        attestedContainer.isHidden = true
    }
}

private final class LetterHeaderView: UITableViewHeaderFooterView {
    static let reuseIdentifier = "LetterHeaderView"

    private let titleLabel = UILabel()
    private let separator = UIView()
    private let baseFont: UIFont
    private var separatorHeightConstraint: NSLayoutConstraint?

    override init(reuseIdentifier: String?) {
        self.baseFont = UIFont(name: WurdaFonts.interSemiBold.postScriptName, size: WurdaFontMetrics.sectionHeadingSize)
            ?? .preferredFont(forTextStyle: .footnote)
        super.init(reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        var config = UIBackgroundConfiguration.listPlainHeaderFooter()
        config.backgroundColor = WordsUIKitPalette.bgPage
        backgroundConfiguration = config

        separator.backgroundColor = WordsUIKitPalette.border
        separator.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: baseFont)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = WordsUIKitPalette.textMuted
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(titleLabel)
        contentView.addSubview(separator)

        let sepHeight = separator.heightAnchor.constraint(equalToConstant: 0.5)
        separatorHeightConstraint = sepHeight

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: WurdaSpace.s4),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -WurdaSpace.s2),
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: WurdaSpace.s2),
            titleLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -WurdaSpace.s1),

            separator.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: WurdaSpace.s4),
            separator.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            separator.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            sepHeight,
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let scale = max(1.0, traitCollection.displayScale)
        separatorHeightConstraint?.constant = 1.0 / scale
    }

    func configure(title: String, letter: String, showsBottomSeparator: Bool) {
        separator.isHidden = !showsBottomSeparator
        let scaledFont = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: baseFont)
        titleLabel.font = scaledFont
        let kern = scaledFont.pointSize * WurdaFontMetrics.sectionHeadingTrackingEm
        titleLabel.attributedText = NSAttributedString(
            string: title,
            attributes: [
                .font: scaledFont,
                .foregroundColor: WordsUIKitPalette.textMuted,
                .kern: kern,
            ]
        )

        isAccessibilityElement = true
        accessibilityTraits = [.header]
        accessibilityLabel = title
        accessibilityIdentifier = "section-header-\(letter)"
    }
}

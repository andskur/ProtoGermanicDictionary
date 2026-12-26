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

/// UIKit `UITableView` wrapper backing the A-to-Z words list so jumping to any letter
/// (including `Þ` and `-`, under every filter and Dynamic Type size) lands deterministically
/// with the letter header aligned at the top edge below the pinned search bar.
public struct WordsTableView: UIViewRepresentable {
    public let sections: [WordIndexBrowsing.LetterSection]
    public let filterKey: String
    public let jumpRequest: WordsJumpRequest?
    public let onVisibleLetterChange: (String) -> Void
    public let onSelectEntry: (WordIndex.Entry) -> Void

    public init(
        sections: [WordIndexBrowsing.LetterSection],
        filterKey: String,
        jumpRequest: WordsJumpRequest?,
        onVisibleLetterChange: @escaping (String) -> Void,
        onSelectEntry: @escaping (WordIndex.Entry) -> Void
    ) {
        self.sections = sections
        self.filterKey = filterKey
        self.jumpRequest = jumpRequest
        self.onVisibleLetterChange = onVisibleLetterChange
        self.onSelectEntry = onSelectEntry
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(
            onVisibleLetterChange: onVisibleLetterChange,
            onSelectEntry: onSelectEntry
        )
    }

    public func makeUIView(context: Context) -> UITableView {
        WurdaFonts.registerAll()
        let tableView = WordsUITableView(frame: .zero, style: .plain)
        tableView.backgroundColor = WordsUIKitPalette.bgPage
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
        context.coordinator.updateData(sections: sections, filterKey: filterKey, in: tableView, fromSwiftUIUpdate: true)
        return tableView
    }

    public func updateUIView(_ tableView: UITableView, context: Context) {
        context.coordinator.onVisibleLetterChange = onVisibleLetterChange
        context.coordinator.onSelectEntry = onSelectEntry
        context.coordinator.updateData(sections: sections, filterKey: filterKey, in: tableView, fromSwiftUIUpdate: true)
        if let jumpRequest, jumpRequest.nonce != context.coordinator.lastHandledJumpNonce {
            context.coordinator.lastHandledJumpNonce = jumpRequest.nonce
            context.coordinator.jumpToLetter(jumpRequest.letter, in: tableView)
        }
    }

    @MainActor
    public final class Coordinator: NSObject, UITableViewDataSource, UITableViewDelegate {
        weak var tableView: UITableView?
        var sections: [WordIndexBrowsing.LetterSection] = []
        var filterKey: String = ""
        var lastHandledJumpNonce: Int = -1
        var lastReportedLetter: String = ""
        var onVisibleLetterChange: (String) -> Void
        var onSelectEntry: (WordIndex.Entry) -> Void

        private var isProgrammaticJump = false
        private var lastTotalEntryCount = 0

        init(
            onVisibleLetterChange: @escaping (String) -> Void,
            onSelectEntry: @escaping (WordIndex.Entry) -> Void
        ) {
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

            guard structureChanged else { return }

            let wasEmpty = sections.isEmpty
            sections = newSections
            filterKey = newFilterKey
            lastTotalEntryCount = newTotalCount

            tableView.reloadData()
            if tableView.bounds.height > 0 {
                tableView.layoutIfNeeded()
            }

            if filterChanged || wasEmpty {
                isProgrammaticJump = true
                tableView.setContentOffset(CGPoint(x: 0, y: -tableView.adjustedContentInset.top), animated: false)
                if tableView.bounds.height > 0 {
                    tableView.layoutIfNeeded()
                }
                isProgrammaticJump = false

                if let firstLetter = newSections.first?.letter {
                    reportVisibleLetter(firstLetter, async: fromSwiftUIUpdate)
                }
            } else {
                updateActiveLetterFromScrollPosition(tableView, async: fromSwiftUIUpdate)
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

            reportVisibleLetter(letter, async: true)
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

            // Probe slightly below the pinned section header so the active letter matches the first visible word.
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
            cell.configure(entry: entry, letter: section.letter, row: indexPath.row)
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
            header.configure(title: item.displayTitle, letter: item.letter)
            return header
        }

        public func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
            tableView.deselectRow(at: indexPath, animated: true)
            let entry = sections[indexPath.section].entries[indexPath.row]
            KeyboardDismissal.dismiss()
            onSelectEntry(entry)
        }

        public func scrollViewDidScroll(_ scrollView: UIScrollView) {
            guard let tableView = scrollView as? UITableView else { return }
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

    private static func color(_ spec: WurdaColorTokenSpec) -> UIColor {
        UIColor(named: spec.assetName, in: WurdaColor.bundle, compatibleWith: nil) ?? .systemBackground
    }
}

private final class WordRowCell: UITableViewCell {
    static let reuseIdentifier = "WordRowCell"

    private let lemmaLabel = UILabel()
    private let glossLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        backgroundColor = WordsUIKitPalette.bgPage
        contentView.backgroundColor = WordsUIKitPalette.bgPage

        let selectedBG = UIView()
        selectedBG.backgroundColor = WordsUIKitPalette.bgHover
        selectedBackgroundView = selectedBG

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

        let stack = UIStackView(arrangedSubviews: [lemmaLabel, glossLabel])
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)

        let minHeight = contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: WurdaLayout.minTouchTarget)
        minHeight.priority = .defaultHigh

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: WurdaSpace.s4),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -WurdaSpace.s2),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: WurdaSpace.s2),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -WurdaSpace.s2),
            minHeight,
        ])
    }

    func configure(entry: WordIndex.Entry, letter: String, row: Int) {
        let displayLemma = AppFormatting.displayLemma(entry.lemma, attested: entry.attested)
        lemmaLabel.text = WurdaTypography.lemmaDisplayString(displayLemma)
        glossLabel.text = entry.gloss
        glossLabel.isHidden = entry.gloss.isEmpty

        isAccessibilityElement = true
        accessibilityTraits = [.button]
        accessibilityLabel = entry.gloss.isEmpty ? displayLemma : "\(displayLemma), \(entry.gloss)"
        accessibilityIdentifier = "word-row-\(letter)-\(row)"
    }
}

private final class LetterHeaderView: UITableViewHeaderFooterView {
    static let reuseIdentifier = "LetterHeaderView"

    private let titleLabel = UILabel()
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

        let separator = UIView()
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

    func configure(title: String, letter: String) {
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

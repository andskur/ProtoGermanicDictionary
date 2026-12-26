import SwiftUI
import WurdaDesign

public struct MacAlphabetRailView: View {
    public let sections: [WordIndexBrowsing.LetterSection]
    public let activeLetter: String
    public let onJump: (String) -> Void

    @State private var lastDraggedLetter: String?

    public init(
        sections: [WordIndexBrowsing.LetterSection],
        activeLetter: String,
        onJump: @escaping (String) -> Void
    ) {
        self.sections = sections
        self.activeLetter = activeLetter
        self.onJump = onJump
    }

    public var body: some View {
        GeometryReader { geo in
            let count = max(1, sections.count)
            let verticalPadding: CGFloat = 8
            let availableHeight = max(1, geo.size.height - verticalPadding * 2)
            let rowHeight = min(22, availableHeight / CGFloat(count))
            let totalHeight = rowHeight * CGFloat(count)
            let topOffset = max(verticalPadding, (geo.size.height - totalHeight) / 2)
            let fontSize = min(10.5, max(8.5, rowHeight * 0.56))
            let pillSize = min(18, max(13, rowHeight - 2))

            VStack(spacing: 0) {
                ForEach(sections) { section in
                    let isSelected = activeLetter == section.letter
                    Button {
                        onJump(section.letter)
                    } label: {
                        Text(section.displayTitle)
                            .font(.custom(WurdaFonts.interSemiBold.postScriptName, size: fontSize))
                            .foregroundStyle(isSelected ? WurdaColor.onAccent : WurdaColor.accent)
                            .frame(width: pillSize, height: pillSize)
                            .background {
                                if isSelected {
                                    Circle().fill(WurdaColor.accent)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: rowHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("mac-alphabet-\(section.letter)")
                    .accessibilityLabel("Jump to letter \(section.displayTitle)")
                }
            }
            .padding(.top, topOffset)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        let localY = value.location.y - topOffset
                        let rawIndex = Int(floor(localY / rowHeight))
                        let clamped = min(max(0, rawIndex), sections.count - 1)
                        let letter = sections[clamped].letter
                        if lastDraggedLetter != letter {
                            lastDraggedLetter = letter
                            onJump(letter)
                        }
                    }
                    .onEnded { _ in
                        lastDraggedLetter = nil
                    }
            )
        }
    }
}

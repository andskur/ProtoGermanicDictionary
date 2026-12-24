import SwiftUI
import WurdaDesign
import WurdaDesignUI

public struct BrowseWordsView: View {
    @Bindable var appState: AppState
    let metadata: LoadedPackMetadata

    @State private var selectedFilter: WordIndexBrowsing.KindFilter = .all
    @State private var activeLetter: String = "a"

    public init(appState: AppState, metadata: LoadedPackMetadata) {
        self.appState = appState
        self.metadata = metadata
    }

    private var sections: [WordIndexBrowsing.LetterSection] {
        WordIndexBrowsing.sections(from: appState.wordIndex?.entries ?? [], filter: selectedFilter)
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .trailing) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0, pinnedViews: []) {
                        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                            Text("All words")
                                .font(WurdaTypography.title)
                                .foregroundStyle(WurdaColor.textPrimary)
                                .accessibilityAddTraits(.isHeader)

                            if selectedFilter != .all {
                                Text("\(AppFormatting.formatCount(sections.reduce(0) { $0 + $1.entries.count })) \(selectedFilter.rawValue.lowercased())")
                                    .font(WurdaTypography.small)
                                    .foregroundStyle(WurdaColor.textSecondary)
                            }
                        }
                        .padding(.horizontal, WurdaSpace.s4)
                        .padding(.bottom, WurdaSpace.s3)

                        ForEach(sections) { section in
                            Text(section.displayTitle)
                                .font(WurdaTypography.sectionHeading)
                                .foregroundStyle(WurdaColor.textMuted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, WurdaSpace.s4)
                                .padding(.top, WurdaSpace.s3)
                                .padding(.bottom, WurdaSpace.s1)
                                .id(section.letter)
                                .onAppear {
                                    activeLetter = section.letter
                                }

                            ForEach(section.entries) { entry in
                                NavigationLink(value: WordRoute(idOrLemma: entry.id)) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(WurdaTypography.lemmaDisplayString(AppFormatting.displayLemma(entry.lemma, attested: entry.attested)))
                                            .font(WurdaTypography.lemmaList)
                                            .foregroundStyle(WurdaColor.textPrimary)
                                        Text(entry.gloss)
                                            .font(WurdaTypography.body)
                                            .foregroundStyle(WurdaColor.textSecondary)
                                            .lineLimit(2)
                                    }
                                    .frame(maxWidth: .infinity, minHeight: WurdaLayout.minTouchTarget, alignment: .leading)
                                    .padding(.leading, WurdaSpace.s4)
                                    .padding(.trailing, 34)
                                    .padding(.vertical, WurdaSpace.s2)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                Divider()
                                    .overlay(WurdaColor.border)
                                    .padding(.leading, WurdaSpace.s4)
                                    .padding(.trailing, 34)
                            }
                        }
                    }
                    .frame(maxWidth: 700, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.bottom, WurdaSpace.s6)
                }

                if sections.count > 1 {
                    alphabetRail(proxy: proxy)
                        .padding(.trailing, 4)
                }
            }
        }
        .background(WurdaColor.bgPage.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Filter by kind", selection: $selectedFilter) {
                        ForEach(WordIndexBrowsing.KindFilter.allCases) { filter in
                            Text(filter.rawValue).tag(filter)
                        }
                    }
                } label: {
                    Text(selectedFilter.rawValue)
                        .font(WurdaTypography.bodySemibold)
                        .foregroundStyle(WurdaColor.accent)
                }
                .accessibilityLabel("Filter by kind: \(selectedFilter.rawValue)")
            }
        }
    }

    private func alphabetRail(proxy: ScrollViewProxy) -> some View {
        VStack(spacing: 1) {
            ForEach(sections) { section in
                Button {
                    activeLetter = section.letter
                    withAnimation(.easeInOut(duration: 0.15)) {
                        proxy.scrollTo(section.letter, anchor: .top)
                    }
                } label: {
                    Text(section.displayTitle)
                        .font(WurdaTypography.label)
                        .foregroundStyle(activeLetter == section.letter ? WurdaColor.onAccent : WurdaColor.accent)
                        .frame(width: 22, height: 22)
                        .background {
                            if activeLetter == section.letter {
                                Circle().fill(WurdaColor.accent)
                            }
                        }
                        .frame(minWidth: 28, minHeight: 18)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Jump to letter \(section.displayTitle)")
            }
        }
        .padding(.vertical, WurdaSpace.s1)
    }
}

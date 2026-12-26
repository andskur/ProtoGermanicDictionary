import AppKit
import SwiftUI
import WurdaDesign

public struct MacMainWindowView: View {
    @Bindable var appState: AppState
    @Bindable var macModel: MacAppModel
    let metadata: LoadedPackMetadata

    public init(appState: AppState, macModel: MacAppModel, metadata: LoadedPackMetadata) {
        self.appState = appState
        self.macModel = macModel
        self.metadata = metadata
    }

    public var body: some View {
        NavigationSplitView(columnVisibility: $macModel.columnVisibility) {
            sidebarView
                .navigationSplitViewColumnWidth(min: 190, ideal: 215, max: 260)
        } detail: {
            detailContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(WurdaColor.bgPage)
        }
        .navigationTitle(macModel.activeToolbarTitle)
        .toolbar {
            toolbarContent
        }
        .background(MacWindowAutosaveAccessor())
        .frame(minWidth: 900, minHeight: 600)
    }

    private var sidebarView: some View {
        List(selection: Binding<MacSidebarSection?>(
            get: { macModel.selectedSection },
            set: { newValue in
                if let newValue {
                    macModel.selectSection(newValue)
                }
            }
        )) {
            ForEach(MacSidebarGroup.allCases) { group in
                Section(group.rawValue) {
                    ForEach(group.sections) { section in
                        sidebarRow(section)
                            .tag(section)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(WurdaColor.bgHover.opacity(0.45))
    }

    @ViewBuilder
    private func sidebarRow(_ section: MacSidebarSection) -> some View {
        if let assetImage = section.assetImage {
            Label {
                Text(section.title)
                    .font(WurdaTypography.body)
            } icon: {
                Image(assetImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 16)
            }
            .accessibilityIdentifier("mac-sidebar-\(section.rawValue)")
        } else if let systemImage = section.systemImage {
            Label {
                Text(section.title)
                    .font(WurdaTypography.body)
            } icon: {
                Image(systemName: systemImage)
            }
            .accessibilityIdentifier("mac-sidebar-\(section.rawValue)")
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        switch macModel.selectedSection {
        case .words:
            MacWordsSectionView(appState: appState, macModel: macModel)
        case .wordOfTheDay:
            MacWordOfTheDayView(appState: appState, macModel: macModel)
        case .carvedInRunes:
            MacCarvedInRunesView(appState: appState, macModel: macModel, metadata: metadata)
        case .savedWords:
            MacSavedPreviewView(appState: appState, macModel: macModel)
        case .runes:
            MacToolPlaceholderView(title: "Runes", subtitle: "Write and read \(AppConfig.current.scriptName) runes.")
        case .names:
            MacToolPlaceholderView(title: "Names", subtitle: "Build \(AppConfig.current.languageName) personal names.")
        case .verse:
            MacToolPlaceholderView(title: "Verse", subtitle: "Find words that alliterate or rhyme.")
        case .compare:
            MacComparePlaceholderView(appState: appState, macModel: macModel)
        case .drafts:
            MacToolPlaceholderView(title: "Drafts", subtitle: "Compose and export runic inscription drafts.")
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if macModel.supportsHistoryNavigation {
            ToolbarItemGroup(placement: .navigation) {
                Button {
                    macModel.goBack()
                } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(!macModel.canGoBack)
                .help("Back (\u{2318}[)")

                Button {
                    macModel.goForward()
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(!macModel.canGoForward)
                .help("Forward (\u{2318}])")
            }
        }

        ToolbarItemGroup(placement: .primaryAction) {
            if macModel.isViewingWord, let detail = macModel.activeWordDetail {
                let isSaved = appState.isSaved(detail.id)
                Button {
                    macModel.toggleSaveCurrentWord(in: appState)
                } label: {
                    Text(isSaved ? "Saved" : "Save")
                }
                .help(isSaved ? "Remove from saved words (\u{2318}S)" : "Save word (\u{2318}S)")
                .accessibilityIdentifier("mac-toolbar-save")

                Button {
                    macModel.compareCurrentWord()
                } label: {
                    Text("Compare")
                }
                .help("Compare this word with others")
                .accessibilityIdentifier("mac-toolbar-compare")
            }

            if macModel.currentRunesText != nil {
                Button {
                    macModel.copyCurrentRunes()
                } label: {
                    Text(macModel.copiedRunesNotice ? "Copied" : "Copy runes")
                }
                .help("Copy runes (\u{21E7}\u{2318}C)")
                .accessibilityIdentifier("mac-toolbar-copy-runes")
            }
        }
    }
}

private struct MacWindowAutosaveAccessor: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = WindowConfigView()
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class WindowConfigView: NSView {
        private var configuredWindow: NSWindow?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window, window !== configuredWindow else { return }
            configuredWindow = window
            window.minSize = NSSize(width: 900, height: 600)
            window.setFrameAutosaveName("ProtoGermanicDictionaryMainWindow")
        }
    }
}

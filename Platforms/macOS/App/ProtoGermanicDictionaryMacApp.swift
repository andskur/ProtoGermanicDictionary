import SwiftUI
import WurdaDesign

@main
struct ProtoGermanicDictionaryMacApp: App {
    @State private var appState = AppState()
    @State private var macModel = MacAppModel()

    init() {
        WurdaFonts.registerAll()
    }

    var body: some Scene {
        Window(AppConfig.current.appDisplayName, id: "main") {
            Group {
                switch appState.phase {
                case .loading:
                    VStack(spacing: 12) {
                        ProgressView()
                            .tint(WurdaColor.accent)
                        Text("Opening dictionary...")
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(WurdaColor.bgPage)

                case .ready(let metadata):
                    MacMainWindowView(appState: appState, macModel: macModel, metadata: metadata)

                case .failed(let error):
                    PackErrorView(error: error) {
                        Task {
                            await appState.loadPacks()
                        }
                    }
                }
            }
            .task {
                await appState.startIfNeeded()
            }
        }
        .defaultSize(width: 1320, height: 840)
        .commands {
            CommandGroup(replacing: .saveItem) {
                Button(
                    macModel.activeWordDetail.map { appState.isSaved($0.id) ? "Remove Saved Word" : "Save Word" } ?? "Save Word"
                ) {
                    macModel.toggleSaveCurrentWord(in: appState)
                }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(!macModel.isViewingWord)
            }

            CommandGroup(after: .textEditing) {
                Button("Find Words") {
                    macModel.triggerFind()
                }
                .keyboardShortcut("f", modifiers: .command)

                Button("Copy Runes") {
                    macModel.copyCurrentRunes()
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .disabled(macModel.currentRunesText == nil)
            }

            CommandMenu("Go") {
                Button("Back") {
                    macModel.goBack()
                }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(!macModel.canGoBack)

                Button("Forward") {
                    macModel.goForward()
                }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(!macModel.canGoForward)

                Divider()

                ForEach(MacSidebarSection.allCases) { section in
                    Button(section.title) {
                        macModel.selectSection(section)
                    }
                    .keyboardShortcut(KeyEquivalent(section.shortcutCharacter), modifiers: .command)
                }
            }
        }
    }
}

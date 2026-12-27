import SwiftUI
import UIKit
import WurdaDesign
import WurdaDesignUI

@main
struct ProtoGermanicDictionaryApp: App {
    @State private var appState = AppState(onBeforeFirstLoad: {
        LegacyStoreCleanup.run()
    })
    @State private var watchSyncBridge: WatchSavedWordsSyncBridge?

    init() {
        WurdaFonts.registerAll()
        WurdaNavigationAppearance.apply()
        PadAppearance.applyIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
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
                    .background(WurdaColor.bgPage.ignoresSafeArea())

                case .ready(let metadata):
                    RootTabView(appState: appState, metadata: metadata)

                case .failed(let error):
                    PackErrorView(error: error) {
                        Task {
                            await appState.loadPacks()
                        }
                    }
                }
            }
            .task {
                if watchSyncBridge == nil {
                    let bridge = WatchSavedWordsSyncBridge(appState: appState)
                    bridge.start()
                    watchSyncBridge = bridge
                }
                await appState.startIfNeeded()
            }
        }
    }
}

enum PadAppearance {
    @MainActor
    static func applyIfNeeded() {
        guard UIDevice.current.userInterfaceIdiom == .pad else { return }
        guard let bgPage = UIColor(
            named: WurdaColorTokens.bgPage.assetName,
            in: WurdaColor.bundle,
            compatibleWith: nil
        ) else { return }
        let primary = UIColor(
            named: WurdaColorTokens.textPrimary.assetName,
            in: WurdaColor.bundle,
            compatibleWith: nil
        )
        let accent = UIColor(
            named: WurdaColorTokens.accent.assetName,
            in: WurdaColor.bundle,
            compatibleWith: nil
        )

        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = bgPage
        nav.shadowColor = .clear
        if let primary {
            nav.titleTextAttributes = [.foregroundColor: primary]
            nav.largeTitleTextAttributes = [.foregroundColor: primary]
        }
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().tintColor = accent
    }
}

/// Paints `WurdaColor.bgPage` on enclosing UIKit container views (window, tab bar,
/// split view, and navigation controller) on iPad so the top strip behind the
/// floating tab bar never shows pure white or pure black.
struct PadContainerBackground: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> PadContainerBackgroundController {
        PadContainerBackgroundController()
    }

    func updateUIViewController(_ uiViewController: PadContainerBackgroundController, context: Context) {
        uiViewController.applyBackground()
    }
}

final class PadContainerBackgroundController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
    }

    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        applyBackground()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        applyBackground()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        applyBackground()
    }

    func applyBackground() {
        guard UIDevice.current.userInterfaceIdiom == .pad else { return }
        guard let bgPage = UIColor(
            named: WurdaColorTokens.bgPage.assetName,
            in: WurdaColor.bundle,
            compatibleWith: nil
        ) else { return }
        view.window?.backgroundColor = bgPage
        tabBarController?.view.backgroundColor = bgPage
        splitViewController?.view.backgroundColor = bgPage
        navigationController?.view.backgroundColor = bgPage
        var cursor: UIViewController? = parent
        while let current = cursor {
            current.view.backgroundColor = bgPage
            cursor = current.parent
        }
    }
}

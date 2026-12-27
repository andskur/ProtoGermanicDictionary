import SwiftUI
import UIKit
import WurdaDesign

public struct LabelsGuideView: View {
    private let isSplitDetailRoot: Bool

    public init(isSplitDetailRoot: Bool = false) {
        self.isSplitDetailRoot = isSplitDetailRoot
    }

    public var body: some View {
        Group {
            if isSplitDetailRoot {
                LabelsGuideContentView(
                    maxWidth: UIDevice.current.userInterfaceIdiom == .pad ? 840 : 700,
                    headerTitle: "How to read the labels"
                )
                .background(WurdaColor.bgPage.ignoresSafeArea())
                .toolbar(.hidden, for: .navigationBar)
            } else {
                LabelsGuideContentView(maxWidth: UIDevice.current.userInterfaceIdiom == .pad ? 840 : 700)
                    .background(WurdaColor.bgPage.ignoresSafeArea())
                    .navigationTitle("How to read the labels")
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
    }
}

import SwiftUI
import UIKit
import WurdaDesign

public struct LabelsGuideView: View {
    public init() {}

    public var body: some View {
        LabelsGuideContentView(maxWidth: UIDevice.current.userInterfaceIdiom == .pad ? 840 : 700)
            .background(WurdaColor.bgPage.ignoresSafeArea())
            .navigationTitle("How to read the labels")
            .navigationBarTitleDisplayMode(.inline)
    }
}

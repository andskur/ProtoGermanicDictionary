import SwiftUI
import UIKit
import WurdaDesign

public struct DataLicencesView: View {
    let metadata: LoadedPackMetadata
    private let isSplitDetailRoot: Bool

    public init(metadata: LoadedPackMetadata, isSplitDetailRoot: Bool = false) {
        self.metadata = metadata
        self.isSplitDetailRoot = isSplitDetailRoot
    }

    public var body: some View {
        Group {
            if isSplitDetailRoot {
                DataLicencesContentView(
                    metadata: metadata,
                    maxWidth: UIDevice.current.userInterfaceIdiom == .pad ? 840 : 700,
                    headerTitle: "Data and licences"
                )
                .background(WurdaColor.bgPage.ignoresSafeArea())
                .toolbar(.hidden, for: .navigationBar)
            } else {
                DataLicencesContentView(
                    metadata: metadata,
                    maxWidth: UIDevice.current.userInterfaceIdiom == .pad ? 840 : 700
                )
                .background(WurdaColor.bgPage.ignoresSafeArea())
                .navigationTitle("Data and licences")
                .navigationBarTitleDisplayMode(.inline)
            }
        }
    }
}

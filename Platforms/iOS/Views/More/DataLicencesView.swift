import SwiftUI
import UIKit
import WurdaDesign

public struct DataLicencesView: View {
    let metadata: LoadedPackMetadata

    public init(metadata: LoadedPackMetadata) {
        self.metadata = metadata
    }

    public var body: some View {
        DataLicencesContentView(
            metadata: metadata,
            maxWidth: UIDevice.current.userInterfaceIdiom == .pad ? 840 : 700
        )
        .background(WurdaColor.bgPage.ignoresSafeArea())
        .navigationTitle("Data and licences")
        .navigationBarTitleDisplayMode(.inline)
    }
}

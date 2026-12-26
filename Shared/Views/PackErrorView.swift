import SwiftUI
import WurdaDesign

/// Clear error state shown when a bundled pack is missing, fails signature
/// verification, or cannot be matched to the bundled word index.
public struct PackErrorView: View {
    public let error: PackStartupError
    public let onRetry: () -> Void

    public init(error: PackStartupError, onRetry: @escaping () -> Void) {
        self.error = error
        self.onRetry = onRetry
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: "exclamationmark.shield")
                    .font(.system(size: 44))
                    .foregroundStyle(WurdaColor.accent)
                    .accessibilityHidden(true)

                Text(error.title)
                    .font(WurdaTypography.heading)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .multilineTextAlignment(.center)

                Text(error.message)
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Button(action: onRetry) {
                    Text("Try again")
                        .font(WurdaTypography.body.weight(.semibold))
                        .frame(minWidth: 160, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(WurdaColor.accent)
            }
            .padding(24)
            .frame(maxWidth: 460)
            .frame(maxWidth: .infinity)
        }
        .background(WurdaColor.bgPage.ignoresSafeArea())
    }
}

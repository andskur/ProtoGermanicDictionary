import SwiftUI

public extension View {
    /// Applies inline navigation bar title display mode on iOS/iPadOS.
    @ViewBuilder
    func wurdaInlineNavigationTitleDisplayMode() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }

    /// Enables native pointer hover highlight on iPadOS.
    @ViewBuilder
    func wurdaPointerHover() -> some View {
        #if os(iOS)
        self.hoverEffect(.highlight)
        #else
        self
        #endif
    }

    /// Enables text selection on platforms that support it (iOS, iPadOS, macOS).
    @ViewBuilder
    func wurdaSelectableText() -> some View {
        #if !os(watchOS)
        self.textSelection(.enabled)
        #else
        self
        #endif
    }
}

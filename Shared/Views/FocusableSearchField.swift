import SwiftUI
import WurdaDesign

/// Search field matching `WurdaDesignUI.SearchField` styling while exposing a direct
/// `FocusState<Bool>.Binding` so keyboard shortcuts such as Command-F reliably focus the input.
public struct FocusableSearchField: View {
    @Binding public var text: String
    public let prompt: String
    public var isFocused: FocusState<Bool>.Binding
    public let onSubmit: (() -> Void)?

    public init(
        text: Binding<String>,
        prompt: String,
        isFocused: FocusState<Bool>.Binding,
        onSubmit: (() -> Void)? = nil
    ) {
        self._text = text
        self.prompt = prompt
        self.isFocused = isFocused
        self.onSubmit = onSubmit
    }

    public var body: some View {
        HStack(spacing: WurdaSpace.s2) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(WurdaColor.textMuted)
                .accessibilityHidden(true)

            TextField(prompt, text: $text)
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.textPrimary)
                .textFieldStyle(.plain)
                .focused(isFocused)
                .onSubmit { onSubmit?() }
                .accessibilityLabel(Text(prompt))

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(WurdaColor.textMuted)
                        .frame(minWidth: WurdaLayout.minTouchTarget, minHeight: WurdaLayout.minTouchTarget)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear search"))
            }
        }
        .padding(.leading, WurdaSpace.s3)
        .padding(.trailing, text.isEmpty ? WurdaSpace.s3 : 0)
        .frame(minHeight: WurdaLayout.minTouchTarget + 4)
        .background(
            RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                .fill(WurdaColor.bgCard)
        )
        .overlay(
            RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                .stroke(WurdaColor.textPrimary, lineWidth: 1.5)
        )
    }
}

import SwiftUI
import WurdaDesign
import WurdaDesignUI

struct WatchRunesView: View {
    let data: WatchRunesData

    var body: some View {
        GeometryReader { proxy in
            let runeCount = max(data.runes.count, 1)
            let baseSize = computedFontSize(width: proxy.size.width, runeCount: runeCount)

            ScrollView {
                VStack(spacing: WurdaSpace.s2 + 2) {
                    Text(data.runes)
                        .font(WurdaTypography.custom(
                            WurdaFonts.notoSansRunic,
                            size: baseSize,
                            relativeTo: .largeTitle
                        ))
                        .foregroundStyle(Color.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                        .minimumScaleFactor(0.45)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Runes: \(data.transliteration)")

                    if !data.transliteration.isEmpty {
                        Text(data.transliteration)
                            .font(WurdaTypography.body)
                            .foregroundStyle(WatchPalette.textPrimary.opacity(0.9))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    WatchLabelPill(data.status)
                        .padding(.top, 2)
                }
                .padding(.horizontal, WurdaSpace.s2)
                .padding(.vertical, WurdaSpace.s3)
                .frame(minHeight: proxy.size.height, alignment: .center)
            }
        }
        .background(Color.black)
        .navigationTitle("Runes")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func computedFontSize(width: CGFloat, runeCount: Int) -> CGFloat {
        let usable = max(width - 16, 100)
        let ideal = usable / CGFloat(min(runeCount, 12)) * 1.45
        return min(max(ideal, 22), 40)
    }
}

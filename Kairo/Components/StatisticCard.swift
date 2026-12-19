import SwiftUI

/// Small summary card: icon, label, big number, optional trend / footnote.
struct StatisticCard: View {
    let symbol: String
    let label: String
    let value: String
    var tint: Color? = nil
    var change: Double? = nil
    var changeSuffix = "vs previous"
    var changeIsPoints = false
    var footnote: String? = nil

    @Environment(\.accentChoice) private var accent

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                IconBadge(symbol: symbol, color: tint ?? accent.color, size: 26)
                Text(label)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(KColor.textSecondary)
                    .lineLimit(1)
            }
            Text(value)
                .font(KFont.statistic)
                .foregroundStyle(KColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            Group {
                if change != nil {
                    TrendIndicator(change: change, suffix: changeSuffix, isPercentagePoints: changeIsPoints)
                } else if let footnote {
                    Text(footnote).font(KFont.caption).foregroundStyle(KColor.textSecondary).lineLimit(1)
                } else {
                    Text(" ").font(KFont.caption)
                }
            }
            .frame(height: 14, alignment: .leading)
        }
        .kairoCard(padding: KSpacing.component, hoverable: true)
        .accessibilityElement(children: .combine)
    }
}

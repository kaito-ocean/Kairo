import SwiftUI

/// Shared chrome for Kairo's modal sheets: header, scrolling body, footer actions.
struct SheetScaffold<Content: View, Footer: View>: View {
    let title: String
    var subtitle: String? = nil
    var symbol: String? = nil
    var width: CGFloat = 520
    @ViewBuilder var content: () -> Content
    @ViewBuilder var footer: () -> Footer

    @Environment(\.accentChoice) private var accent

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                if let symbol { IconBadge(symbol: symbol, color: accent.color, size: 34) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(KFont.sectionTitle).foregroundStyle(KColor.textPrimary)
                    if let subtitle {
                        Text(subtitle).font(KFont.secondary).foregroundStyle(KColor.textSecondary)
                    }
                }
                Spacer()
            }
            .padding(.horizontal, KSpacing.section)
            .padding(.top, KSpacing.section)
            .padding(.bottom, KSpacing.component)

            Divider().overlay(KColor.border)

            ScrollView {
                VStack(alignment: .leading, spacing: KSpacing.card) {
                    content()
                }
                .padding(KSpacing.section)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 560)
            .fixedSize(horizontal: false, vertical: true)

            Divider().overlay(KColor.border)

            HStack(spacing: KSpacing.compact) {
                footer()
            }
            .padding(.horizontal, KSpacing.section)
            .padding(.vertical, KSpacing.component)
        }
        .frame(width: width)
        .background(KColor.card)
    }
}

/// Inline list of validation messages for a form.
struct ValidationMessages: View {
    let problems: [String]

    var body: some View {
        if !problems.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(problems, id: \.self) { problem in
                    Label(problem, systemImage: "exclamationmark.circle")
                        .font(KFont.caption)
                        .foregroundStyle(KColor.error)
                }
            }
        }
    }
}

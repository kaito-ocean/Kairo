import SwiftUI

// MARK: - Card

struct KCardModifier: ViewModifier {
    var padding: CGFloat = KSpacing.card
    var hoverable = false
    @State private var isHovering = false

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: KRadius.card, style: .continuous)
                    .fill(hoverable && isHovering ? KColor.cardHover : KColor.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: KRadius.card, style: .continuous)
                    .strokeBorder(KColor.border, lineWidth: 1)
            )
            .shadow(color: .black.opacity(hoverable && isHovering ? 0.06 : 0.025), radius: hoverable && isHovering ? 10 : 4, y: 2)
            .onHover { hovering in
                guard hoverable else { return }
                withAnimation(.easeOut(duration: 0.15)) { isHovering = hovering }
            }
    }
}

extension View {
    func kairoCard(padding: CGFloat = KSpacing.card, hoverable: Bool = false) -> some View {
        modifier(KCardModifier(padding: padding, hoverable: hoverable))
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.accentChoice) private var accent
    @Environment(\.isEnabled) private var isEnabled
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonBody(configuration: configuration, accent: accent, isEnabled: isEnabled, compact: compact)
    }

    private struct PrimaryButtonBody: View {
        let configuration: Configuration
        let accent: AccentChoice
        let isEnabled: Bool
        let compact: Bool
        @State private var hovering = false

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, compact ? 12 : 16)
                .frame(height: compact ? 30 : 36)
                .background(
                    RoundedRectangle(cornerRadius: KRadius.control, style: .continuous)
                        .fill(accent.color)
                        .brightness(configuration.isPressed ? -0.08 : (hovering ? 0.04 : 0))
                )
                .opacity(isEnabled ? 1 : 0.45)
                .scaleEffect(configuration.isPressed ? 0.98 : 1)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
                .onHover { hovering = $0 }
                .contentShape(Rectangle())
        }
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var compact = false
    var destructive = false

    func makeBody(configuration: Configuration) -> some View {
        SecondaryButtonBody(configuration: configuration, isEnabled: isEnabled, compact: compact, destructive: destructive)
    }

    private struct SecondaryButtonBody: View {
        let configuration: Configuration
        let isEnabled: Bool
        let compact: Bool
        let destructive: Bool
        @State private var hovering = false

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(destructive ? KColor.error : KColor.textPrimary)
                .padding(.horizontal, compact ? 10 : 14)
                .frame(height: compact ? 30 : 36)
                .background(
                    RoundedRectangle(cornerRadius: KRadius.control, style: .continuous)
                        .fill(hovering || configuration.isPressed ? KColor.subtleFill : KColor.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: KRadius.control, style: .continuous)
                        .strokeBorder(KColor.border, lineWidth: 1)
                )
                .opacity(isEnabled ? 1 : 0.45)
                .onHover { hovering = $0 }
                .contentShape(Rectangle())
        }
    }
}

/// Square icon-only button with hover state and a mandatory tooltip.
struct IconButton: View {
    let symbol: String
    let help: String
    var size: CGFloat = 32
    var isActive = false
    let action: () -> Void

    @Environment(\.accentChoice) private var accent
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isActive ? accent.color : KColor.textSecondary)
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: KRadius.control, style: .continuous)
                        .fill(hovering ? KColor.subtleFill : KColor.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: KRadius.control, style: .continuous)
                        .strokeBorder(KColor.border, lineWidth: 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

/// A small borderless text link, e.g. "View all habits".
struct LinkButton: View {
    let title: String
    var symbol: String? = "arrow.right"
    let action: () -> Void
    @Environment(\.accentChoice) private var accent
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                if let symbol { Image(systemName: symbol).font(.system(size: 10, weight: .semibold)) }
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(accent.color)
            .opacity(hovering ? 0.75 : 1)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

// MARK: - Checkbox

/// Round animated checkbox used for habits and tasks.
struct KCheckbox: View {
    let isOn: Bool
    var tint: Color? = nil
    var size: CGFloat = 20
    var label: String = ""
    let action: () -> Void

    @Environment(\.accentChoice) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false
    @State private var pulse = false

    var body: some View {
        let color = tint ?? accent.color
        Button {
            if !isOn && !reduceMotion {
                pulse = true
                Task { try? await Task.sleep(for: .milliseconds(220)); pulse = false }
            }
            action()
        } label: {
            ZStack {
                Circle()
                    .strokeBorder(isOn ? color : (hovering ? color.opacity(0.7) : KColor.textTertiary), lineWidth: 1.5)
                    .background(Circle().fill(isOn ? color : .clear))
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.5, weight: .bold))
                    .foregroundStyle(.white)
                    .scaleEffect(isOn ? 1 : 0.3)
                    .opacity(isOn ? 1 : 0)
            }
            .frame(width: size, height: size)
            .scaleEffect(pulse ? 1.18 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.55), value: isOn)
            .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.5), value: pulse)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "Completed" : "Not completed")
        .accessibilityAddTraits(.isToggle)
    }
}

// MARK: - Headers

struct PageHeader<Trailing: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: KSpacing.component) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(KFont.pageTitle)
                    .foregroundStyle(KColor.textPrimary)
                Text(subtitle)
                    .font(KFont.body)
                    .foregroundStyle(KColor.textSecondary)
            }
            Spacer(minLength: KSpacing.component)
            trailing()
        }
    }
}

extension PageHeader where Trailing == EmptyView {
    init(title: String, subtitle: String) {
        self.init(title: title, subtitle: subtitle, trailing: { EmptyView() })
    }
}

struct CardHeader<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: KSpacing.compact) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(KFont.cardTitle).foregroundStyle(KColor.textPrimary)
                if let subtitle {
                    Text(subtitle).font(KFont.secondary).foregroundStyle(KColor.textSecondary)
                }
            }
            Spacer(minLength: KSpacing.compact)
            trailing()
        }
    }
}

extension CardHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.init(title: title, subtitle: subtitle, trailing: { EmptyView() })
    }
}

// MARK: - Empty state

struct EmptyStateView: View {
    let symbol: String
    let title: String
    var message: String? = nil
    var actionTitle: String? = nil
    var compact = false
    var action: (() -> Void)? = nil

    @Environment(\.accentChoice) private var accent

    var body: some View {
        VStack(spacing: compact ? 8 : 12) {
            ZStack {
                Circle().fill(accent.softFill).frame(width: compact ? 40 : 60, height: compact ? 40 : 60)
                Image(systemName: symbol)
                    .font(.system(size: compact ? 17 : 24, weight: .medium))
                    .foregroundStyle(accent.color)
            }
            Text(title)
                .font(compact ? KFont.bodyMedium : KFont.cardTitle)
                .foregroundStyle(KColor.textPrimary)
                .multilineTextAlignment(.center)
            if let message {
                Text(message)
                    .font(KFont.secondary)
                    .foregroundStyle(KColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)
            }
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(PrimaryButtonStyle(compact: compact))
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, compact ? KSpacing.component : KSpacing.major)
    }
}

// MARK: - Segmented tabs

struct SegmentedTabs<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    let title: (Value) -> String
    var count: ((Value) -> Int?)? = nil

    @Environment(\.accentChoice) private var accent
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let selected = option == selection
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { selection = option }
                } label: {
                    HStack(spacing: 6) {
                        Text(title(option))
                        if let value = count?(option) {
                            Text("\(value)")
                                .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(selected ? accent.color.opacity(0.15) : KColor.subtleFill))
                                .foregroundStyle(selected ? accent.color : KColor.textSecondary)
                        }
                    }
                    .font(.system(size: 12, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? KColor.textPrimary : KColor.textSecondary)
                    .padding(.horizontal, 11)
                    .frame(height: 28)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(KColor.card)
                                .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
                                .matchedGeometryEffect(id: "tab", in: namespace)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(KColor.subtleFill))
    }
}

// MARK: - Small pieces

struct TagView: View {
    let text: String
    var color: Color = KColor.textSecondary
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: 3) {
            if let symbol { Image(systemName: symbol).font(.system(size: 9, weight: .semibold)) }
            Text(text)
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(color)
        .padding(.horizontal, 7)
        .padding(.vertical, 2.5)
        .background(Capsule().fill(color.opacity(0.12)))
        .lineLimit(1)
    }
}

/// Colored rounded square holding an SF Symbol.
struct IconBadge: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 32

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            .fill(color.opacity(0.14))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: symbol)
                    .font(.system(size: size * 0.45, weight: .semibold))
                    .foregroundStyle(color)
            )
            .accessibilityHidden(true)
    }
}

/// "+12% vs previous period" style indicator.
struct TrendIndicator: View {
    /// Fractional change, e.g. 0.12 for +12 %. Nil hides the indicator.
    let change: Double?
    var suffix: String = "vs previous"
    var isPercentagePoints = false

    var body: some View {
        if let change, change.isFinite {
            let positive = change >= 0
            HStack(spacing: 3) {
                Image(systemName: positive ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 9, weight: .bold))
                Text(isPercentagePoints
                     ? "\(positive ? "+" : "")\(Int((change * 100).rounded())) pts"
                     : "\(positive ? "+" : "")\(Int((change * 100).rounded()))%")
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                Text(suffix).font(KFont.caption).foregroundStyle(KColor.textSecondary)
            }
            .foregroundStyle(abs(change) < 0.005 ? KColor.textSecondary : (positive ? KColor.success : KColor.error))
        }
    }
}

// MARK: - Logo

/// Kairo's geometric four-point star.
nonisolated struct FourPointStar: Shape {
    var innerRatio: CGFloat = 0.28

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let ir = r * innerRatio
        var path = Path()
        for i in 0..<8 {
            let angle = CGFloat(i) * .pi / 4 - .pi / 2
            let radius = i.isMultiple(of: 2) ? r : ir
            let point = CGPoint(x: c.x + cos(angle) * radius, y: c.y + sin(angle) * radius)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

struct KairoLogo: View {
    var size: CGFloat = 28
    @Environment(\.accentChoice) private var accent

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            .fill(
                LinearGradient(colors: [accent.color, accent.color.opacity(0.72)], startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .frame(width: size, height: size)
            .overlay(FourPointStar().fill(.white).padding(size * 0.2))
            .accessibilityHidden(true)
    }
}

// MARK: - Hover helper

struct HoverHighlight: ViewModifier {
    var cornerRadius: CGFloat = KRadius.control
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(hovering ? KColor.subtleFill : .clear)
            )
            .onHover { hovering = $0 }
    }
}

extension View {
    func hoverHighlight(cornerRadius: CGFloat = KRadius.control) -> some View {
        modifier(HoverHighlight(cornerRadius: cornerRadius))
    }
}

/// Labeled form field used in editor sheets.
struct FormField<Content: View>: View {
    let label: String
    var hint: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(KColor.textSecondary)
            content()
            if let hint {
                Text(hint).font(KFont.caption).foregroundStyle(KColor.textTertiary)
            }
        }
    }
}

/// Text field styled for Kairo forms.
struct KTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .textFieldStyle(.plain)
            .font(KFont.body)
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: KRadius.control, style: .continuous).fill(KColor.background))
            .overlay(RoundedRectangle(cornerRadius: KRadius.control, style: .continuous).strokeBorder(KColor.border))
    }
}

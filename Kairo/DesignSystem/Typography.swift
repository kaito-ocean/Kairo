import SwiftUI

/// Kairo's type scale. All sizes use SF Pro through the system font.
enum KFont {
    static let pageTitle = Font.system(size: 30, weight: .semibold)
    static let sectionTitle = Font.system(size: 18, weight: .semibold)
    static let cardTitle = Font.system(size: 15, weight: .semibold)
    static let body = Font.system(size: 13.5)
    static let bodyMedium = Font.system(size: 13.5, weight: .medium)
    static let secondary = Font.system(size: 12)
    static let caption = Font.system(size: 11)
    static let captionMedium = Font.system(size: 11, weight: .medium)
    static let statistic = Font.system(size: 30, weight: .bold).monospacedDigit()
    static let statisticSmall = Font.system(size: 22, weight: .bold).monospacedDigit()
    static let timer = Font.system(size: 30, weight: .semibold, design: .rounded).monospacedDigit()
}

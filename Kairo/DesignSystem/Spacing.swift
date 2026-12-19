import CoreGraphics

/// Kairo's spacing scale (points).
enum KSpacing {
    /// 4 pt
    static let tiny: CGFloat = 4
    /// 8 pt
    static let compact: CGFloat = 8
    /// 12 pt
    static let standard: CGFloat = 12
    /// 16 pt
    static let component: CGFloat = 16
    /// 20 pt
    static let card: CGFloat = 20
    /// 24 pt
    static let section: CGFloat = 24
    /// 32 pt
    static let major: CGFloat = 32
}

enum KRadius {
    static let small: CGFloat = 6
    static let control: CGFloat = 8
    static let card: CGFloat = 14
}

enum KLayout {
    static let sidebarWidth: CGFloat = 220
    static let minWindowWidth: CGFloat = 1050
    static let minWindowHeight: CGFloat = 700
    static let pagePadding: CGFloat = 32
    static let maxContentWidth: CGFloat = 1280
    static let detailPanelWidth: CGFloat = 340
}

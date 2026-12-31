import SwiftUI

/// Pilote design system: a quiet "private bank" identity.
/// Warm porcelain canvas, pure white elevated surfaces, deep emerald money moments.
enum Theme {
    // MARK: - Surfaces

    static let canvas = Color.dynamic(light: 0xF7F5F0, dark: 0x0F1210)
    static let surface = Color.dynamic(light: 0xFFFFFF, dark: 0x191D1B)
    static let surfaceRaised = Color.dynamic(light: 0xFFFFFF, dark: 0x212624)
    static let separator = Color.dynamic(light: 0xE8E4DC, dark: 0x2E3432)

    // MARK: - Ink

    static let ink = Color.dynamic(light: 0x17201C, dark: 0xF4F2ED)
    static let inkSecondary = Color.dynamic(light: 0x6B7280, dark: 0x9BA3A0)
    static let inkTertiary = Color.dynamic(light: 0x9CA3AF, dark: 0x717977)

    // MARK: - Accents

    static let emerald = Color.dynamic(light: 0x0E6F5C, dark: 0x2FA98E)
    static let emeraldDeep = Color.dynamic(light: 0x0A5546, dark: 0x186B59)
    static let emeraldTint = Color.dynamic(light: 0xE6F0ED, dark: 0x14312A)
    static let brass = Color.dynamic(light: 0xC9A227, dark: 0xD9B845)
    static let brassTint = Color.dynamic(light: 0xF8F1DC, dark: 0x33290C)
    static let terracotta = Color.dynamic(light: 0xC24C2E, dark: 0xE0714F)
    static let terracottaTint = Color.dynamic(light: 0xFAEBE6, dark: 0x38160D)
    static let azure = Color.dynamic(light: 0x2563EB, dark: 0x6C9BFF)
    static let azureTint = Color.dynamic(light: 0xE7EDFD, dark: 0x14224A)
    static let slateTint = Color.dynamic(light: 0xF0F0EE, dark: 0x272B2A)

    // MARK: - Metrics

    static let cardRadius: CGFloat = 20
    static let tileRadius: CGFloat = 16
    static let hMargin: CGFloat = 20
}

extension Color {
    /// Builds a color that adapts to the interface style from two hex values.
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

extension UIColor {
    nonisolated convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}

// MARK: - Reusable surface styling

struct CardSurface: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = Theme.cardRadius

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Theme.surface)
            .clipShape(.rect(cornerRadius: radius))
            .shadow(color: Color.black.opacity(0.05), radius: 12, x: 0, y: 4)
    }
}

extension View {
    /// Applies the standard elevated white card treatment.
    func cardSurface(padding: CGFloat = 16, radius: CGFloat = Theme.cardRadius) -> some View {
        modifier(CardSurface(padding: padding, radius: radius))
    }

    /// Applies the app canvas background, ignoring safe areas.
    func canvasBackground() -> some View {
        background(Theme.canvas.ignoresSafeArea())
    }
}

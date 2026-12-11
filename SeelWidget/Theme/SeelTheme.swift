import UIKit

/// Experimental: default look of the Seel widgets; copy and mutate to brand them.
public struct SeelTheme {

    /// Experimental: colour tokens. Defaults are chosen so every text/background pair stays at or above 4.5:1.
    public struct Colors {
        public var accent: UIColor = UIColor(hex: "#635BFF")
        public var primaryButtonBackground: UIColor = UIColor(hex: "#000000")
        public var primaryButtonText: UIColor = UIColor(hex: "#FFFFFF")
        public var secondaryButtonBackground: UIColor = UIColor(hex: "#FFFFFF")
        public var secondaryButtonText: UIColor = UIColor(hex: "#000000")
        public var secondaryButtonBorder: UIColor = UIColor(hex: "#000000")
        public var disabledButtonBackground: UIColor = UIColor(hex: "#6B6B6B")
        public var disabledButtonText: UIColor = UIColor(hex: "#FFFFFF")
        public var textPrimary: UIColor = UIColor(hex: "#000000")
        public var textSecondary: UIColor = UIColor(hex: "#5C5F62")
        public var cardBackground: UIColor = UIColor(hex: "#FFFFFF")
        public var cardHeaderBackground: UIColor = UIColor(hex: "#F4F3FF")
        public var cardBorder: UIColor = UIColor(hex: "#E0E4FF")
        public var link: UIColor = UIColor(hex: "#4B44C9")

        public init() {}
    }

    /// Experimental: font tokens.
    public struct Fonts {
        public var title: UIFont = .systemFont(ofSize: 12, weight: .bold)
        public var body: UIFont = .systemFont(ofSize: 14, weight: .regular)
        public var caption: UIFont = .systemFont(ofSize: 12, weight: .regular)
        public var buttonTitle: UIFont = .systemFont(ofSize: 14, weight: .medium)
        public var buttonSubtitle: UIFont = .systemFont(ofSize: 12, weight: .regular)

        public init() {}
    }

    public var colors: Colors
    public var fonts: Fonts
    public var buttonCornerRadius: CGFloat
    public var cardCornerRadius: CGFloat
    public var checkoutPlusCopy: SeelCheckoutPlusCopy

    public init() {
        colors = Colors()
        fonts = Fonts()
        buttonCornerRadius = 4
        cardCornerRadius = 8
        checkoutPlusCopy = SeelCheckoutPlusCopy()
    }

    public static var `default`: SeelTheme { SeelTheme() }
}

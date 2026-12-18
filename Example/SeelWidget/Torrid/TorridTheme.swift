import UIKit
import SeelWidget

public enum TorridTheme {

    // Figma sample for the checkout card; example-level so the SDK theme keeps no one-off token.
    public static let checkoutCardBackground = rgb(0xF9F9FE)
    // A grey that clears 3:1 non-text contrast on the card background.
    public static let checkboxBorder = rgb(0x767676)

    public static func make() -> SeelTheme {
        var theme = SeelTheme.default
        theme.colors.accent = rgb(0x5B4CDB)
        theme.colors.primaryButtonBackground = rgb(0x222222)
        theme.colors.primaryButtonText = rgb(0xFFFFFF)
        theme.colors.secondaryButtonBackground = rgb(0xFFFFFF)
        theme.colors.secondaryButtonText = rgb(0x000000)
        theme.colors.secondaryButtonBorder = rgb(0x000000)
        // Figma's grey is lighter than 4.5:1 against white text, so it is darkened.
        theme.colors.disabledButtonBackground = rgb(0x707070)
        theme.colors.disabledButtonText = rgb(0xFFFFFF)
        theme.colors.textPrimary = rgb(0x000000)
        theme.colors.textSecondary = rgb(0x666666)
        theme.colors.cardBackground = rgb(0xFFFFFF)
        theme.colors.cardHeaderBackground = rgb(0xEEEBFF)
        theme.colors.cardBorder = rgb(0xD6D6D6)
        theme.colors.link = rgb(0x000000)
        theme.buttonCornerRadius = 2
        theme.cardCornerRadius = 2

        theme.fonts.title = .systemFont(ofSize: 14, weight: .bold) // BRAND FONT: Torrid swaps in its own UIFont here
        theme.fonts.body = .systemFont(ofSize: 14, weight: .regular)
        theme.fonts.caption = .systemFont(ofSize: 12, weight: .regular)

        theme.checkoutPlusCopy.primaryTitle = "CHECKOUT+ | {total}"
        theme.checkoutPlusCopy.primarySubtitle = "{subtotal} + {price} {name}"
        theme.checkoutPlusCopy.disabledTitle = "CHECKOUT+"
        theme.checkoutPlusCopy.secondaryTitle = "CHECKOUT | {subtotal}"
        return theme
    }

    private static func rgb(_ value: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1
        )
    }
}

enum TorridCardParts {

    static let learnMoreText = "Learn more"

    static func poweredByLabel(theme: SeelTheme, size: CGFloat = 10) -> UILabel {
        let label = UILabel()
        label.text = "Powered by Seel"
        label.font = .systemFont(ofSize: size, weight: .regular)
        label.textColor = theme.colors.textSecondary
        label.accessibilityIdentifier = "torrid.poweredBy"
        return label
    }

    static func underlined(_ text: String, font: UIFont, color: UIColor) -> NSAttributedString {
        NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: color,
            .underlineStyle: NSUnderlineStyle.single.rawValue,
        ])
    }

    static func priceText(_ quote: QuotesResponse) -> String {
        formatMoney(quote.price.map(roundedHalfUp), currency: quote.currency, options: FormatMoneyOptions(showCurrency: false))
    }

    // formatMoney's NumberFormatter rounds half to even, while the summary rounds half up; one rule keeps every price
    // on the screen the same.
    static func roundedHalfUp(_ value: Double) -> Double {
        var source = Decimal(string: String(value)) ?? Decimal(value)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &source, 2, .plain)
        return NSDecimalNumber(decimal: rounded).doubleValue
    }

    static func titleText(_ quote: QuotesResponse, theme: SeelTheme) -> String {
        let name = quote.extraInfo?.widgetTitle ?? theme.checkoutPlusCopy.defaultProductName
        return "\(name) for \(priceText(quote))"
    }

    static func shouldShow(_ data: WFPWidgetLayoutData) -> Bool {
        if let quote = data.quoteResponse { return TorridBagState.isUsable(quote) }
        return data.loading
    }
}

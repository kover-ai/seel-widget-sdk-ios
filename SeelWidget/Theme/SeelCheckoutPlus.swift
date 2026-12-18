import Foundation

/// Experimental: copy templates for the Checkout+ buttons; placeholders are {price} {subtotal} {total} {name}.
public struct SeelCheckoutPlusCopy: Equatable {
    public var primaryTitle: String
    public var primarySubtitle: String?
    public var disabledTitle: String?
    public var secondaryTitle: String
    public var defaultProductName: String

    public init(
        primaryTitle: String = "Checkout + {price} {name}",
        primarySubtitle: String? = nil,
        disabledTitle: String? = nil,
        secondaryTitle: String = "Checkout without {name}",
        defaultProductName: String = "Protection"
    ) {
        self.primaryTitle = primaryTitle
        self.primarySubtitle = primarySubtitle
        self.disabledTitle = disabledTitle
        self.secondaryTitle = secondaryTitle
        self.defaultProductName = defaultProductName
    }
}

/// Experimental: what the host knows about the cart and quote; the labels are derived from it.
public struct SeelCheckoutPlusState: Equatable {
    public var subtotal: Double
    public var currency: String
    public var quotePrice: Double?
    public var isLoading: Bool
    public var productName: String?
    public var optedIn: Bool
    public var isEligible: Bool
    public var ineligibleReason: String?

    public init(
        subtotal: Double,
        currency: String,
        quotePrice: Double? = nil,
        isLoading: Bool = false,
        productName: String? = nil,
        optedIn: Bool = false,
        isEligible: Bool = true,
        ineligibleReason: String? = nil
    ) {
        self.subtotal = subtotal
        self.currency = currency
        self.quotePrice = quotePrice
        self.isLoading = isLoading
        self.productName = productName
        self.optedIn = optedIn
        self.isEligible = isEligible
        self.ineligibleReason = ineligibleReason
    }
}

enum SeelCheckoutPlusLabels {
    struct Resolved: Equatable {
        var primaryVisible: Bool
        var primaryEnabled: Bool
        var primaryLoading: Bool
        var primaryTitle: String
        var primarySubtitle: String?
        var secondaryTitle: String
    }

    static func resolve(state: SeelCheckoutPlusState, copy: SeelCheckoutPlusCopy) -> Resolved {
        let secondary = fill(copy.secondaryTitle, state: state, copy: copy)
        let disabledOrPrimary = copy.disabledTitle ?? copy.primaryTitle

        if state.isLoading {
            return Resolved(
                primaryVisible: true, primaryEnabled: false, primaryLoading: true,
                primaryTitle: fill(disabledOrPrimary, state: state, copy: copy),
                primarySubtitle: nil, secondaryTitle: secondary)
        }
        if finite(state.quotePrice) == nil {
            return Resolved(
                primaryVisible: false, primaryEnabled: false, primaryLoading: false,
                primaryTitle: "", primarySubtitle: nil, secondaryTitle: secondary)
        }
        if !state.isEligible {
            let subtitle = state.ineligibleReason ?? copy.primarySubtitle
            return Resolved(
                primaryVisible: true, primaryEnabled: false, primaryLoading: false,
                primaryTitle: fill(disabledOrPrimary, state: state, copy: copy),
                primarySubtitle: subtitle.map { fill($0, state: state, copy: copy) },
                secondaryTitle: secondary)
        }
        return Resolved(
            primaryVisible: true, primaryEnabled: true, primaryLoading: false,
            primaryTitle: fill(copy.primaryTitle, state: state, copy: copy),
            primarySubtitle: copy.primarySubtitle.map { fill($0, state: state, copy: copy) },
            secondaryTitle: secondary)
    }

    static func round2(_ value: Decimal) -> Decimal {
        var source = value
        var result = Decimal()
        NSDecimalRound(&result, &source, 2, .plain)
        return result
    }

    private static func money(_ amount: Decimal, currency: String) -> String {
        // Already at 2 places, so the formatter's own half-even rounding has nothing left to round.
        // Labels show "$213.85", not the widget's "$213.85 USD", so the code suffix is off.
        formatMoney(
            NSDecimalNumber(decimal: amount).doubleValue,
            currency: currency,
            options: FormatMoneyOptions(showCurrency: false)
        )
    }

    // A host NaN or Infinity is treated like a missing amount, matching Android where BigDecimal throws on it.
    private static func finite(_ value: Double?) -> Double? {
        guard let value = value, value.isFinite else { return nil }
        return value
    }

    // Decimal comes from the shortest decimal string, never the binary Double, so 2.675 stays 2.675.
    private static func decimal(_ value: Double) -> Decimal {
        Decimal(string: String(value)) ?? Decimal(value)
    }

    private static func fill(_ template: String, state: SeelCheckoutPlusState, copy: SeelCheckoutPlusCopy) -> String {
        let subtotal = finite(state.subtotal).map(decimal)
        let price = finite(state.quotePrice).map(decimal)
        let values: [String: String?] = [
            "subtotal": subtotal.map { money(round2($0), currency: state.currency) },
            "price": price.map { money(round2($0), currency: state.currency) },
            "total": subtotal.flatMap { sub in price.map { money(round2(sub + $0), currency: state.currency) } },
            "name": {
                if let name = state.productName, !name.isEmpty { return name }
                return copy.defaultProductName
            }(),
        ]

        // One pass over the template so a product name containing "{price}" is never re-expanded.
        guard let regex = try? NSRegularExpression(pattern: "\\{([A-Za-z]+)\\}") else { return template }
        let source = template as NSString
        var output = ""
        var cursor = 0
        for match in regex.matches(in: template, range: NSRange(location: 0, length: source.length)) {
            output += source.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
            let key = source.substring(with: match.range(at: 1))
            if let known = values[key] {
                output += known ?? ""
            } else {
                output += source.substring(with: match.range)
            }
            cursor = match.range.location + match.range.length
        }
        output += source.substring(from: cursor)

        return output.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
    }
}

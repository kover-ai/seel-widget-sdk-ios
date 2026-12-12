import Foundation
import SeelWidget

public enum TorridScenario: Int, CaseIterable {
    case shipOnly, optedIn, mixedCart, loading, error

    public var title: String {
        switch self {
        case .shipOnly: return "Ship only"
        case .optedIn: return "Opted in"
        case .mixedCart: return "Mixed cart"
        case .loading: return "Loading"
        case .error: return "Error"
        }
    }
}

public struct TorridSummaryRow: Equatable {
    public let title: String
    public let amount: String
}

public final class TorridBagState {

    // One slot is enough: each screen claims it and binds its card in viewWillAppear, and unbinds the card when covered.
    public var onChange: (() -> Void)?

    public private(set) var optedIn = false { didSet { onChange?() } }
    public private(set) var quote: QuotesResponse? { didSet { onChange?() } }
    public private(set) var isLoading = false
    public private(set) var isMixedCart = false

    private(set) var pendingRequest: Int?
    private var requestCount = 0

    public let subtotal: Double
    public let currency: String

    public init(subtotal: Double = TorridFixtures.bagSubtotal, currency: String = "USD", quote: QuotesResponse? = nil) {
        self.subtotal = subtotal
        self.currency = currency
        self.quote = quote
    }

    // The SDK opt-in callback lands here too, so an ineligible cart can never be opted in.
    public func setOptedIn(_ value: Bool) {
        optedIn = value && !isMixedCart
    }

    public func setLoading(_ value: Bool) {
        pendingRequest = nil
        isLoading = value
        onChange?()
    }

    public func setQuote(_ value: QuotesResponse?, loading: Bool = false) {
        pendingRequest = nil
        isLoading = loading
        quote = value
    }

    // Loading belongs to one request: a request whose screen goes away may never report back, and ending it
    // must not end a newer request another screen started.
    public func beginRequest() -> Int {
        requestCount += 1
        pendingRequest = requestCount
        isLoading = true
        onChange?()
        return requestCount
    }

    public func finishRequest(_ id: Int, quote value: QuotesResponse?) {
        guard id == pendingRequest else { return }
        setQuote(value)
    }

    public func cancelRequest(_ id: Int) {
        guard id == pendingRequest else { return }
        pendingRequest = nil
        isLoading = false
        onChange?()
    }

    // Offline demo only: the live card states come from the real quote, and CI tests and screenshots
    // cover these scenarios with the fixture quote.
    public func apply(_ scenario: TorridScenario) {
        let fixtureQuote = try? TorridFixtures.quote()
        isMixedCart = scenario == .mixedCart
        switch scenario {
        case .shipOnly, .mixedCart:
            optedIn = false
            setQuote(fixtureQuote)
        case .optedIn:
            optedIn = true
            setQuote(fixtureQuote)
        case .loading:
            setQuote(nil, loading: true)
        case .error:
            setQuote(nil)
        }
    }

    // The cards and the total share this rule, so a card is never shown for a price the total leaves out.
    public static func isUsable(_ quote: QuotesResponse) -> Bool {
        guard quote.status == .accepted, let price = quote.price else { return false }
        return price.isFinite
    }

    // A rejected or missing quote means no price, so a stale opt-in can never reach the total.
    public var quotePrice: Double? {
        guard !isLoading, let quote = quote, Self.isUsable(quote) else { return nil }
        return quote.price
    }

    public var productName: String? { quote?.extraInfo?.widgetTitle }

    private var displayName: String {
        productName ?? TorridTheme.make().checkoutPlusCopy.defaultProductName
    }

    public var checkoutPlusState: SeelCheckoutPlusState {
        return SeelCheckoutPlusState(
            subtotal: subtotal, currency: currency, quotePrice: quotePrice, isLoading: isLoading,
            productName: productName, optedIn: optedIn, isEligible: !isMixedCart,
            ineligibleReason: isMixedCart ? TorridFixtures.mixedCartReason(productName: displayName) : nil)
    }

    public var summaryRows: [TorridSummaryRow] {
        var rows = [TorridSummaryRow(title: "Subtotal", amount: money(subtotal))]
        var total = decimal(subtotal)
        if optedIn, !isMixedCart, let price = quotePrice {
            rows.append(TorridSummaryRow(title: displayName, amount: money(price)))
            total += decimal(price)
        }
        rows.append(TorridSummaryRow(title: "Estimated total", amount: money(total)))
        return rows
    }

    // Decimal comes from the shortest decimal string so 211.87 + 1.98 is exactly 213.85.
    private func decimal(_ value: Double) -> Decimal {
        Decimal(string: String(value)) ?? Decimal(value)
    }

    private func money(_ value: Double) -> String {
        money(decimal(value))
    }

    private func money(_ value: Decimal) -> String {
        var source = value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &source, 2, .plain)
        return formatMoney(
            NSDecimalNumber(decimal: rounded).doubleValue, currency: currency,
            options: FormatMoneyOptions(showCurrency: false))
    }
}

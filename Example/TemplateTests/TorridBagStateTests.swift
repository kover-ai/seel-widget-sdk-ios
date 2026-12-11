import XCTest
import ExampleTemplate
@testable import SeelWidget

@MainActor
final class TorridBagStateTests: XCTestCase {

    private typealias S = TemplateTestSupport

    private func makeState(subtotal: Double = TorridFixtures.bagSubtotal) -> TorridBagState {
        TorridBagState(subtotal: subtotal, quote: try? TorridFixtures.quote())
    }

    private func amounts(_ state: TorridBagState) -> [String] { state.summaryRows.map { $0.amount } }

    func testFixtureRequestDecodesWithTheBagSubtotal() throws {
        let request = try TorridFixtures.request(subtotal: 211.87)
        XCTAssertEqual(request.type, "seel-wfp")
        XCTAssertFalse(request.isDefaultOn)
        XCTAssertEqual(request.lineItems.first?.price, 211.87)
        XCTAssertEqual(request.lineItems.first?.finalPrice, 211.87)
        XCTAssertEqual(request.shippingAddress.country, "US")
        XCTAssertEqual(request.customer.email, "demo@example.com")
    }

    func testShipOnlyHasNoWorryFreeRowAndTotalEqualsSubtotal() {
        let state = makeState()
        state.apply(.shipOnly)
        XCTAssertEqual(state.summaryRows.map { $0.title }, ["Subtotal", "Estimated total"])
        XCTAssertEqual(amounts(state), ["$211.87", "$211.87"])
    }

    func testOptedInAddsTheRowAndTheTotalIncludesIt() {
        let state = makeState()
        state.apply(.optedIn)
        XCTAssertEqual(state.summaryRows.map { $0.title }, ["Subtotal", "Worry-Free Purchase®", "Estimated total"])
        XCTAssertEqual(amounts(state), ["$211.87", "$1.98", "$213.85"])
    }

    func testTorridStringsComeFromTheSameState() {
        let state = makeState()
        let plus = SeelCheckoutPlusView()
        plus.theme = TorridTheme.make()
        plus.state = state.checkoutPlusState
        XCTAssertEqual(
            plus.primaryButton.accessibilityLabel,
            "CHECKOUT+ | $213.85, $211.87 + $1.98 Worry-Free Purchase®")
        XCTAssertEqual(plus.secondaryButton.accessibilityLabel, "CHECKOUT | $211.87")
    }

    func testQuoteErrorAfterOptInDropsTheRowTotalAndCheckoutPlus() {
        let state = makeState()
        state.apply(.optedIn)
        state.apply(.error)
        XCTAssertTrue(state.optedIn)
        XCTAssertNil(state.quotePrice)
        XCTAssertEqual(amounts(state), ["$211.87", "$211.87"])
        let resolved = SeelCheckoutPlusLabels.resolve(state: state.checkoutPlusState, copy: TorridTheme.make().checkoutPlusCopy)
        XCTAssertFalse(resolved.primaryVisible)
    }

    func testRejectedQuoteAfterOptInDropsTheRowTotalAndCheckoutPlus() throws {
        let state = makeState()
        state.apply(.optedIn)
        state.setQuote(try S.quote(status: "rejected"))
        XCTAssertNil(state.quotePrice)
        XCTAssertEqual(state.summaryRows.count, 2)
        XCTAssertEqual(amounts(state).last, "$211.87")
        let resolved = SeelCheckoutPlusLabels.resolve(state: state.checkoutPlusState, copy: TorridTheme.make().checkoutPlusCopy)
        XCTAssertFalse(resolved.primaryVisible)
    }

    func testMixedCartDisablesCheckoutPlusWithTheHostReason() {
        let state = makeState()
        state.apply(.mixedCart)
        let plusState = state.checkoutPlusState
        XCTAssertFalse(plusState.isEligible)
        XCTAssertEqual(plusState.ineligibleReason, "Worry-Free Purchase® is only available when all items ship to your home.")
        let resolved = SeelCheckoutPlusLabels.resolve(state: plusState, copy: TorridTheme.make().checkoutPlusCopy)
        XCTAssertTrue(resolved.primaryVisible)
        XCTAssertFalse(resolved.primaryEnabled)
        XCTAssertEqual(resolved.primarySubtitle, plusState.ineligibleReason)
    }

    func testLoadingShowsNoPriceAndNoRow() {
        let state = makeState()
        state.setOptedIn(true)
        state.apply(.loading)
        XCTAssertNil(state.quotePrice)
        XCTAssertEqual(state.summaryRows.count, 2)
        XCTAssertTrue(state.checkoutPlusState.isLoading)
    }

    func testChangesNotifyTheScreen() {
        let state = makeState()
        var calls = 0
        state.onChange = { calls += 1 }
        state.setOptedIn(true)
        XCTAssertGreaterThan(calls, 0)
    }

    func testNoQuoteMeansNoPriceByDefault() {
        let state = TorridBagState()
        XCTAssertNil(state.quote)
        XCTAssertNil(state.quotePrice)
    }

    func testMixedCartCannotBeOptedInEvenThroughTheSetter() {
        let state = makeState()
        state.apply(.mixedCart)
        state.setOptedIn(true)
        XCTAssertFalse(state.optedIn)
        XCTAssertEqual(state.summaryRows.count, 2)
    }

    // 1.005 is a tie that a Double path renders as $1.00; the Decimal recipe rounds it half up to $1.01.
    func testAmountsRoundHalfUpFromTheDecimalString() {
        let state = makeState(subtotal: 1.005)
        XCTAssertEqual(amounts(state).first, "$1.01")
        XCTAssertNotEqual(amounts(state).first, formatMoney(1.005, currency: "USD", options: FormatMoneyOptions(showCurrency: false)))
    }
}

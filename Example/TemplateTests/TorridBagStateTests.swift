import XCTest
import ExampleTemplate
@testable import SeelWidget

@MainActor
final class TorridBagStateTests: XCTestCase {

    private typealias S = TemplateTestSupport

    private func amounts(_ state: TorridBagState) -> [String] { state.summaryRows.map { $0.amount } }

    func testShipOnlyHasNoWorryFreeRowAndTotalEqualsSubtotal() {
        let state = TorridBagState()
        state.apply(.shipOnly)
        XCTAssertEqual(state.summaryRows.map { $0.title }, ["Subtotal", "Estimated total"])
        XCTAssertEqual(amounts(state), ["$211.87", "$211.87"])
    }

    func testCheckoutPlusTapOptsInAndCheckoutTapOptsOut() {
        let state = TorridBagState()
        state.setOptedIn(true)
        XCTAssertTrue(state.optedIn)
        state.setOptedIn(false)
        XCTAssertFalse(state.optedIn)
    }

    func testOptedInAddsTheRowAndSumsInDecimal() {
        let state = TorridBagState()
        state.apply(.optedIn)
        XCTAssertEqual(state.summaryRows.map { $0.title }, ["Subtotal", "Worry-Free Purchase®", "Estimated total"])
        XCTAssertEqual(amounts(state), ["$211.87", "$1.98", "$213.85"])
    }

    func testTorridStringsComeFromTheSameState() {
        let state = TorridBagState()
        let plus = SeelCheckoutPlusView()
        plus.theme = TorridTheme.make()
        plus.state = state.checkoutPlusState
        XCTAssertEqual(
            plus.primaryButton.accessibilityLabel,
            "CHECKOUT+ | $213.85, $211.87 + $1.98 Worry-Free Purchase®")
        XCTAssertEqual(plus.secondaryButton.accessibilityLabel, "CHECKOUT | $211.87")
    }

    func testQuoteErrorAfterOptInDropsTheRowTotalAndCheckoutPlus() {
        let state = TorridBagState()
        state.apply(.optedIn)
        state.apply(.error)
        XCTAssertTrue(state.optedIn)
        XCTAssertNil(state.quotePrice)
        XCTAssertEqual(amounts(state), ["$211.87", "$211.87"])
        let resolved = SeelCheckoutPlusLabels.resolve(state: state.checkoutPlusState, copy: TorridTheme.make().checkoutPlusCopy)
        XCTAssertFalse(resolved.primaryVisible)
    }

    func testRejectedQuoteAfterOptInDropsTheRowTotalAndCheckoutPlus() throws {
        let state = TorridBagState()
        state.apply(.optedIn)
        state.setQuote(try S.quote(status: "rejected"))
        XCTAssertNil(state.quotePrice)
        XCTAssertEqual(state.summaryRows.count, 2)
        XCTAssertEqual(amounts(state).last, "$211.87")
        let resolved = SeelCheckoutPlusLabels.resolve(state: state.checkoutPlusState, copy: TorridTheme.make().checkoutPlusCopy)
        XCTAssertFalse(resolved.primaryVisible)
    }

    func testMixedCartDisablesCheckoutPlusWithTheHostReason() {
        let state = TorridBagState()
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
        let state = TorridBagState()
        state.setOptedIn(true)
        state.apply(.loading)
        XCTAssertNil(state.quotePrice)
        XCTAssertEqual(state.summaryRows.count, 2)
        XCTAssertTrue(state.checkoutPlusState.isLoading)
    }

    func testChangesNotifyTheScreen() {
        let state = TorridBagState()
        var calls = 0
        state.onChange = { calls += 1 }
        state.setOptedIn(true)
        XCTAssertGreaterThan(calls, 0)
    }
}

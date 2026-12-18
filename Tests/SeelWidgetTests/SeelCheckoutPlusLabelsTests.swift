import XCTest
import UIKit
@testable import SeelWidget

final class SeelCheckoutPlusLabelsTests: XCTestCase {

    private let torrid = SeelCheckoutPlusCopy(
        primaryTitle: "CHECKOUT+ | {total}",
        primarySubtitle: "{subtotal} + {price} {name}",
        disabledTitle: "CHECKOUT+",
        secondaryTitle: "CHECKOUT | {subtotal}",
        defaultProductName: "Worry-Free Purchase®"
    )

    private func state(
        subtotal: Double = 211.87,
        price: Double? = 1.98,
        loading: Bool = false,
        eligible: Bool = true,
        reason: String? = nil,
        name: String? = "Worry-Free Purchase®"
    ) -> SeelCheckoutPlusState {
        SeelCheckoutPlusState(
            subtotal: subtotal, currency: "USD", quotePrice: price, isLoading: loading,
            productName: name, isEligible: eligible, ineligibleReason: reason)
    }

    private func resolve(_ s: SeelCheckoutPlusState, _ copy: SeelCheckoutPlusCopy? = nil) -> SeelCheckoutPlusLabels.Resolved {
        SeelCheckoutPlusLabels.resolve(state: s, copy: copy ?? torrid)
    }

    func testRule1LoadingIsVisibleDisabledWithDisabledTitleAndNoSubtitle() {
        let r = resolve(state(price: nil, loading: true))
        XCTAssertTrue(r.primaryVisible)
        XCTAssertFalse(r.primaryEnabled)
        XCTAssertTrue(r.primaryLoading)
        XCTAssertEqual(r.primaryTitle, "CHECKOUT+")
        XCTAssertNil(r.primarySubtitle)
    }

    func testRule1BeatsRule3WhenLoadingAndIneligible() {
        let r = resolve(state(loading: true, eligible: false, reason: "nope"))
        XCTAssertTrue(r.primaryLoading)
        XCTAssertNil(r.primarySubtitle)
    }

    func testRule2NoQuoteHidesPrimaryAndKeepsSecondary() {
        let r = resolve(state(price: nil))
        XCTAssertFalse(r.primaryVisible)
        XCTAssertFalse(r.primaryLoading)
        XCTAssertEqual(r.secondaryTitle, "CHECKOUT | $211.87")
    }

    func testRule3IneligibleIsDisabledWithReasonAsSubtitle() {
        let r = resolve(state(eligible: false, reason: "Only when all items ship to your home."))
        XCTAssertTrue(r.primaryVisible)
        XCTAssertFalse(r.primaryEnabled)
        XCTAssertFalse(r.primaryLoading)
        XCTAssertEqual(r.primaryTitle, "CHECKOUT+")
        XCTAssertEqual(r.primarySubtitle, "Only when all items ship to your home.")
    }

    func testRule3FallsBackToPrimarySubtitleWithoutReason() {
        let r = resolve(state(eligible: false))
        XCTAssertEqual(r.primarySubtitle, "$211.87 + $1.98 Worry-Free Purchase®")
    }

    func testRule3UsesPrimaryTitleWhenNoDisabledTitle() {
        var copy = torrid
        copy.disabledTitle = nil
        XCTAssertEqual(resolve(state(eligible: false), copy).primaryTitle, "CHECKOUT+ | $213.85")
    }

    func testRule4TorridCopyFillsLiveAmounts() {
        let r = resolve(state())
        XCTAssertTrue(r.primaryVisible)
        XCTAssertTrue(r.primaryEnabled)
        XCTAssertFalse(r.primaryLoading)
        XCTAssertEqual(r.primaryTitle, "CHECKOUT+ | $213.85")
        XCTAssertEqual(r.primarySubtitle, "$211.87 + $1.98 Worry-Free Purchase®")
        XCTAssertEqual(r.secondaryTitle, "CHECKOUT | $211.87")
    }

    func testSecondaryIsResolvedInEveryRule() {
        let states = [state(price: nil, loading: true), state(price: nil), state(eligible: false), state()]
        for s in states {
            XCTAssertEqual(resolve(s).secondaryTitle, "CHECKOUT | $211.87")
        }
    }

    func testRoundingSumsInDecimalNotBinary() {
        // A Double sum gives 0.01499..., which rounds to $0.01.
        let copy = SeelCheckoutPlusCopy(primaryTitle: "{total}")
        XCTAssertEqual(resolve(state(subtotal: 0.001, price: 0.014), copy).primaryTitle, "$0.02")
    }

    func testNonFiniteQuotePriceIsTreatedAsNoQuote() {
        let r = resolve(state(price: .nan))
        XCTAssertFalse(r.primaryVisible)
        XCTAssertEqual(r.secondaryTitle, "CHECKOUT | $211.87")
        XCTAssertFalse(resolve(state(price: .infinity)).primaryVisible)
    }

    func testNonFiniteSubtotalRendersEmptyAmounts() {
        let r = resolve(state(subtotal: .nan))
        XCTAssertEqual(r.secondaryTitle, "CHECKOUT |")
        XCTAssertEqual(r.primaryTitle, "CHECKOUT+ |")
        XCTAssertEqual(r.primarySubtitle, "+ $1.98 Worry-Free Purchase®")
    }

    func testOnlySpacesAreCollapsedAndStripped() {
        let copy = SeelCheckoutPlusCopy(primaryTitle: " \tA   B\n ")
        XCTAssertEqual(resolve(state(), copy).primaryTitle, "\tA B\n")
    }

    func testRoundingIsHalfUpNotHalfEven() {
        let copy = SeelCheckoutPlusCopy(primaryTitle: "{total}")
        XCTAssertEqual(resolve(state(subtotal: 0.125, price: 0), copy).primaryTitle, "$0.13")
    }

    func testRoundingIgnoresBinaryRepresentationOf2675() {
        let copy = SeelCheckoutPlusCopy(primaryTitle: "{total}")
        XCTAssertEqual(resolve(state(subtotal: 2.675, price: 0), copy).primaryTitle, "$2.68")
    }

    func testUnknownPlaceholderIsKeptVerbatim() {
        let copy = SeelCheckoutPlusCopy(primaryTitle: "Pay {foo} {price}")
        XCTAssertEqual(resolve(state(), copy).primaryTitle, "Pay {foo} $1.98")
    }

    func testNilProductNameUsesDefaultProductName() {
        XCTAssertEqual(resolve(state(name: nil)).primarySubtitle, "$211.87 + $1.98 Worry-Free Purchase®")
        let copy = SeelCheckoutPlusCopy(primaryTitle: "Add {name}", defaultProductName: "Cover")
        XCTAssertEqual(resolve(state(name: nil), copy).primaryTitle, "Add Cover")
        XCTAssertEqual(resolve(state(name: ""), copy).primaryTitle, "Add Cover")
    }

    func testLoadingWithNilPriceOnDefaultCopyCollapsesSpaces() {
        let r = resolve(state(price: nil, loading: true, name: nil), SeelCheckoutPlusCopy())
        XCTAssertEqual(r.primaryTitle, "Checkout + Protection")
    }

    func testProductNameContainingPlaceholderIsNotReExpanded() {
        let copy = SeelCheckoutPlusCopy(primaryTitle: "{name}")
        XCTAssertEqual(resolve(state(name: "{price}"), copy).primaryTitle, "{price}")
    }

    func testCopyDefaultsMatchContract() {
        let copy = SeelCheckoutPlusCopy()
        XCTAssertEqual(copy.primaryTitle, "Checkout + {price} {name}")
        XCTAssertNil(copy.primarySubtitle)
        XCTAssertNil(copy.disabledTitle)
        XCTAssertEqual(copy.secondaryTitle, "Checkout without {name}")
        XCTAssertEqual(copy.defaultProductName, "Protection")
        XCTAssertEqual(SeelTheme.default.checkoutPlusCopy, copy)
    }

    func testStateDefaults() {
        let s = SeelCheckoutPlusState(subtotal: 1, currency: "USD")
        XCTAssertNil(s.quotePrice)
        XCTAssertFalse(s.isLoading)
        XCTAssertFalse(s.optedIn)
        XCTAssertTrue(s.isEligible)
        XCTAssertNil(s.productName)
        XCTAssertNil(s.ineligibleReason)
    }
}

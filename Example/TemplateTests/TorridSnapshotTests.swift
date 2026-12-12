import XCTest
import UIKit
import ExampleTemplate
@testable import SeelWidget

@MainActor
final class TorridSnapshotTests: XCTestCase {

    private typealias S = TemplateTestSupport

    private func plusState(
        price: Double? = 1.98,
        loading: Bool = false,
        eligible: Bool = true,
        optedIn: Bool = false
    ) -> SeelCheckoutPlusState {
        let name = "Worry-Free Purchase®"
        return SeelCheckoutPlusState(
            subtotal: TorridFixtures.bagSubtotal, currency: "USD", quotePrice: price, isLoading: loading,
            productName: name, optedIn: optedIn, isEligible: eligible,
            ineligibleReason: eligible ? nil : TorridFixtures.mixedCartReason(productName: name))
    }

    // The Torrid theme lives in ExampleTemplate, which SeelWidgetTests cannot see, so these views are rendered here.
    @discardableResult
    private func snapshotPlus(_ name: String, _ state: SeelCheckoutPlusState) -> SeelCheckoutPlusView {
        let plus = SeelCheckoutPlusView(theme: TorridTheme.make())
        plus.state = state
        let host = UIView()
        host.backgroundColor = .white
        plus.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(plus)
        NSLayoutConstraint.activate([
            plus.topAnchor.constraint(equalTo: host.topAnchor, constant: 16),
            plus.bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: -16),
            plus.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 16),
            plus.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -16),
        ])
        let fitted = host.systemLayoutSizeFitting(
            CGSize(width: 390, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel)
        host.frame = CGRect(x: 0, y: 0, width: 390, height: fitted.height)
        TemplateSnapshotLog.emit(name: name, view: host)
        return plus
    }

    // Sized to the scroll content so the PNG shows the whole screen; the demo scenario picker is not part of the design.
    private func fullScreen(_ controller: UIViewController) -> UIView {
        let view: UIView = controller.view
        view.frame = CGRect(x: 0, y: 0, width: 390, height: 4000)
        view.layoutIfNeeded()
        S.findAny(UISegmentedControl.self, in: view)?.isHidden = true
        view.layoutIfNeeded()
        if let scroll = S.findAny(UIScrollView.self, in: view) {
            view.frame.size.height = scroll.contentSize.height
            view.layoutIfNeeded()
        }
        view.backgroundColor = .white
        return view
    }

    private func bag(_ scenario: TorridScenario) throws -> TorridBagViewController {
        let state = TorridBagState()
        let bag = TorridBagViewController(state: state, loadsQuote: false)
        bag.loadViewIfNeeded()
        bag.viewWillAppear(false)
        state.apply(scenario)
        let card = try XCTUnwrap(S.findAny(SeelWFPView.self, in: bag.view))
        card.applyQuoteResult(.success(try S.quote()))
        return bag
    }

    private func checkout(_ scenario: TorridScenario) throws -> TorridCheckoutViewController {
        let state = TorridBagState()
        let checkout = TorridCheckoutViewController(state: state, loadsQuote: false)
        checkout.loadViewIfNeeded()
        checkout.viewWillAppear(false)
        state.apply(scenario)
        for card in S.findAll(SeelWFPView.self, in: checkout.view) {
            card.applyQuoteResult(.success(try S.quote()))
        }
        return checkout
    }

    func testSnapshotCheckoutPlusTorridEnabled() {
        snapshotPlus("checkout-plus-torrid-enabled", plusState())
    }

    func testSnapshotCheckoutPlusTorridOptedIn() {
        snapshotPlus("checkout-plus-torrid-opted-in", plusState(optedIn: true))
    }

    func testSnapshotCheckoutPlusTorridDisabled() {
        snapshotPlus("checkout-plus-torrid-disabled", plusState(eligible: false))
    }

    func testSnapshotCheckoutPlusTorridLoading() {
        let plus = snapshotPlus("checkout-plus-torrid-loading", plusState(price: nil, loading: true))
        // An unwindowed spinner may not draw into the PNG, so the loading state is asserted directly.
        XCTAssertTrue(plus.spinner.isAnimating)
    }

    func testSnapshotCheckoutPlusTorridNoQuote() {
        snapshotPlus("checkout-plus-torrid-no-quote", plusState(price: nil))
    }

    func testSnapshotBagShipOnly() throws {
        TemplateSnapshotLog.emit(name: "torrid-bag-ship-only", view: fullScreen(try bag(.shipOnly)))
    }

    func testSnapshotBagMixedCart() throws {
        TemplateSnapshotLog.emit(name: "torrid-bag-mixed-cart", view: fullScreen(try bag(.mixedCart)))
    }

    func testSnapshotCheckoutOptedIn() throws {
        TemplateSnapshotLog.emit(name: "torrid-checkout-opted-in", view: fullScreen(try checkout(.optedIn)))
    }

    func testSnapshotCheckoutOptedOut() throws {
        TemplateSnapshotLog.emit(name: "torrid-checkout-opted-out", view: fullScreen(try checkout(.shipOnly)))
    }

    func testSnapshotReview() throws {
        let screen = fullScreen(try checkout(.optedIn))
        let review = try XCTUnwrap(S.find(UIView.self, id: "torrid.checkout.review", in: screen))
        // The card has a clear background, so it moves onto an opaque white host to keep the PNG from being transparent.
        let host = UIView()
        host.backgroundColor = .white
        review.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(review)
        NSLayoutConstraint.activate([
            review.topAnchor.constraint(equalTo: host.topAnchor, constant: 16),
            review.bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: -16),
            review.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 16),
            review.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -16),
        ])
        let fitted = host.systemLayoutSizeFitting(
            CGSize(width: 390, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel)
        host.frame = CGRect(x: 0, y: 0, width: 390, height: fitted.height)
        TemplateSnapshotLog.emit(name: "torrid-review", view: host)
    }
}

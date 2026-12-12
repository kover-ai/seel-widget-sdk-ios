import XCTest
import UIKit
import ExampleTemplate
@testable import SeelWidget

@MainActor
final class TorridCartCardLayoutTests: XCTestCase {

    private typealias S = TemplateTestSupport

    private func renderedCard() throws -> (SeelWFPView, ActionSpyProvider) {
        let spy = ActionSpyProvider(TorridCartCardLayout())
        let view = S.host(spy)
        view.applyQuoteResult(.success(try S.quote()))
        S.layOut(view)
        return (view, spy)
    }

    func testHeaderShowsTitleWithPriceAndDisclaimer() throws {
        let (view, _) = try renderedCard()
        XCTAssertFalse(view.isHidden)
        XCTAssertEqual(S.find(UILabel.self, id: "torrid.cart.title", in: view)?.text, "Worry-Free Purchase® for $1.98")
        XCTAssertEqual(S.find(UILabel.self, id: "torrid.cart.disclaimer", in: view)?.text, "Available only when all items ship to your home.")
        XCTAssertEqual(S.find(UIActivityIndicatorView.self, id: "torrid.cart.spinner", in: view)?.isAnimating, false)
    }

    func testHeaderIconIsAnAccentBadgeWithAGlyph() throws {
        let (view, _) = try renderedCard()
        let badge = try XCTUnwrap(S.find(UIView.self, id: "torrid.cart.badge", in: view))
        XCTAssertEqual(badge.backgroundColor, TorridTheme.make().colors.accent)
        XCTAssertNotNil(S.findAny(UIImageView.self, in: badge)?.image)
    }

    func testThreeRowsSplitOnTheFirstNewline() throws {
        let (view, _) = try renderedCard()
        let titles = S.findAll(UILabel.self, id: "torrid.cart.rowTitle", in: view).map { $0.text }
        let captions = S.findAll(UILabel.self, id: "torrid.cart.rowCaption", in: view).map { $0.text }
        XCTAssertEqual(titles, ["Free returns", "30 extra days to return", "Shipping mishaps (lost, stolen, and damaged packages)"])
        XCTAssertEqual(captions, ["Torrid's $6.00 return fee is waived.", "90-day return window, instead of the standard 60 days.", "Covers a refund or free reship."])
    }

    func testEveryRowHasAnIcon() throws {
        let (view, _) = try renderedCard()
        let icons = view.allSubviews.compactMap { $0 as? UIImageView }.filter { $0.image != nil }
        XCTAssertGreaterThanOrEqual(icons.count, 4)
    }

    func testLearnMoreIsTallEnoughAndCallsTheInfoAction() throws {
        let (view, spy) = try renderedCard()
        let button = try XCTUnwrap(S.find(UIButton.self, id: "torrid.cart.learnMore", in: view))
        XCTAssertGreaterThanOrEqual(button.frame.height, 44)
        XCTAssertEqual(button.attributedTitle(for: .normal)?.string, "Learn more")
        button.simulateTap()
        XCTAssertEqual(spy.infoTaps, 1)
    }

    func testPoweredBySeelIsAtLeastTenPoints() throws {
        let (view, _) = try renderedCard()
        let label = try XCTUnwrap(S.find(UILabel.self, id: "torrid.poweredBy", in: view))
        XCTAssertEqual(label.text, "Powered by Seel")
        XCTAssertGreaterThanOrEqual(label.font.pointSize, 10)
    }

    func testHiddenWithoutAQuoteAndForARejectedQuote() throws {
        let view = S.host(TorridCartCardLayout())
        XCTAssertTrue(view.isHidden)

        view.applyQuoteResult(.success(try S.quote()))
        XCTAssertFalse(view.isHidden)
        view.applyQuoteResult(.failure(.noData))
        XCTAssertTrue(view.isHidden)

        view.applyQuoteResult(.success(try S.quote(status: "rejected")))
        XCTAssertTrue(view.isHidden)
    }

    func testAcceptedQuoteWithoutAPriceHidesTheCardAndTheTotalRow() throws {
        let quote = try S.quote(price: "null")
        let view = S.host(TorridCartCardLayout())
        view.applyQuoteResult(.success(quote))
        XCTAssertTrue(view.isHidden)

        let state = TorridBagState(quote: quote)
        state.setOptedIn(true)
        XCTAssertNil(state.quotePrice)
        XCTAssertEqual(state.summaryRows.count, 2)
    }

    func testSpinnerAnimatesOnlyWhileLoading() {
        let layout = TorridCartCardLayout()
        let container = UIView()
        layout.buildLayout(in: container, actions: WFPWidgetLayoutActions(
            onInfoTapped: {}, onToggleChanged: { _ in }, onDisabledTapped: {}))
        func update(loading: Bool) {
            layout.updateLayout(in: container, data: WFPWidgetLayoutData(
                quoteResponse: nil, loading: loading, toggleStyle: .switchStyle, toggleIsOn: false,
                normalBackgroundColor: .white, selectedBackgroundColor: .white,
                disabledBackgroundColor: .white, showDisclaimer: true))
        }
        let spinner = S.find(UIActivityIndicatorView.self, id: "torrid.cart.spinner", in: container)
        update(loading: true)
        XCTAssertEqual(spinner?.isAnimating, true)
        update(loading: false)
        XCTAssertEqual(spinner?.isAnimating, false)
    }

    func testDisclaimerHidesWhenTheHostTurnsItOff() throws {
        let layout = TorridCartCardLayout()
        let container = UIView()
        layout.buildLayout(in: container, actions: WFPWidgetLayoutActions(
            onInfoTapped: {}, onToggleChanged: { _ in }, onDisabledTapped: {}))
        layout.updateLayout(in: container, data: WFPWidgetLayoutData(
            quoteResponse: try S.quote(), loading: false, toggleStyle: .switchStyle, toggleIsOn: false,
            normalBackgroundColor: .white, selectedBackgroundColor: .white,
            disabledBackgroundColor: .white, showDisclaimer: false))

        XCTAssertEqual(S.find(UILabel.self, id: "torrid.cart.disclaimer", in: container)?.isHidden, true)
    }

    func testLoadingWithoutAQuoteShowsTheHeaderWithAnIndicator() {
        let layout = TorridCartCardLayout()
        let container = UIView()
        layout.buildLayout(in: container, actions: WFPWidgetLayoutActions(
            onInfoTapped: {}, onToggleChanged: { _ in }, onDisabledTapped: {}))
        layout.updateLayout(in: container, data: WFPWidgetLayoutData(
            quoteResponse: nil, loading: true, toggleStyle: .switchStyle, toggleIsOn: false,
            normalBackgroundColor: .white, selectedBackgroundColor: .white,
            disabledBackgroundColor: .white, showDisclaimer: true))

        XCTAssertFalse(container.isHidden)
        XCTAssertEqual(S.find(UIActivityIndicatorView.self, id: "torrid.cart.spinner", in: container)?.isAnimating, true)
        XCTAssertNotNil(S.find(UILabel.self, id: "torrid.cart.title", in: container))
        XCTAssertTrue(S.findAll(UILabel.self, id: "torrid.cart.rowTitle", in: container).isEmpty)
    }
}

extension UIView {
    var allSubviews: [UIView] { subviews + subviews.flatMap { $0.allSubviews } }
}

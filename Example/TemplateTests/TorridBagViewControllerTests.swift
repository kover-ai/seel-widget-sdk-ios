import XCTest
import UIKit
@testable import ExampleTemplate
@testable import SeelWidget

@MainActor
final class TorridBagViewControllerTests: XCTestCase {

    private typealias S = TemplateTestSupport

    private func loadedBag(_ state: TorridBagState = TorridBagState(), navigate: @escaping (TorridBagState) -> Void = { _ in }) throws -> (TorridBagViewController, SeelCheckoutPlusView, SeelWFPView) {
        let bag = TorridBagViewController(state: state, loadsQuote: false)
        bag.navigate = navigate
        bag.loadViewIfNeeded()
        bag.viewWillAppear(false)
        let plus = try XCTUnwrap(S.findAny(SeelCheckoutPlusView.self, in: bag.view))
        let card = try XCTUnwrap(S.findAny(SeelWFPView.self, in: bag.view))
        return (bag, plus, card)
    }

    private func drainMainQueue() {
        let drained = expectation(description: "main queue drained")
        DispatchQueue.main.async { drained.fulfill() }
        wait(for: [drained], timeout: 1)
    }

    private func loadedCheckout(_ state: TorridBagState) throws -> (TorridCheckoutViewController, SeelWFPView) {
        let checkout = TorridCheckoutViewController(state: state, loadsQuote: false)
        checkout.loadViewIfNeeded()
        checkout.viewWillAppear(false)
        return (checkout, try XCTUnwrap(S.findAny(SeelWFPView.self, in: checkout.view)))
    }

    private func amounts(_ view: UIView, count: Int) -> [String] {
        (0..<count).compactMap { S.find(UILabel.self, id: "torrid.summary.\($0)", in: view)?.text }
    }

    func testCardsOpenLearnMoreAsAPopOutCard() throws {
        let (_, _, card) = try loadedBag()
        XCTAssertTrue(card.customInfoLayoutProvider is TorridInfoLayout)
    }

    func testCheckoutPlusTapOptsInAndNavigatesOnce() throws {
        let state = TorridBagState(quote: try S.quote())
        var navigations = 0
        let (_, plus, _) = try loadedBag(state) { _ in navigations += 1 }

        plus.primaryButton.simulateTap()
        XCTAssertTrue(state.optedIn)
        XCTAssertEqual(navigations, 1)
    }

    func testCheckoutTapOptsOutAndNavigatesOnce() throws {
        let state = TorridBagState(quote: try S.quote())
        state.setOptedIn(true)
        var navigations = 0
        let (_, plus, _) = try loadedBag(state) { _ in navigations += 1 }

        plus.secondaryButton.simulateTap()
        XCTAssertFalse(state.optedIn)
        XCTAssertEqual(navigations, 1)
    }

    func testRealQuoteReachesTheHolderThroughTheSdkCallback() throws {
        let state = TorridBagState()
        state.setOptedIn(true)
        let (bag, _, card) = try loadedBag(state)
        XCTAssertEqual(amounts(bag.view, count: 3), ["$211.87", "$211.87"])

        card.applyQuoteResult(.success(try S.quote()))
        XCTAssertTrue(state.optedIn)
        XCTAssertEqual(state.quotePrice, 1.98)
        XCTAssertEqual(amounts(bag.view, count: 3), ["$211.87", "$1.98", "$213.85"])
    }

    func testQuoteFailureAfterOptInKeepsTheChoiceButDropsTheRow() throws {
        let state = TorridBagState()
        state.setOptedIn(true)
        let (bag, plus, card) = try loadedBag(state)
        card.applyQuoteResult(.success(try S.quote()))
        card.applyQuoteResult(.failure(.cancelled))

        XCTAssertNil(state.quote)
        XCTAssertTrue(state.optedIn)
        XCTAssertEqual(amounts(bag.view, count: 3), ["$211.87", "$211.87"])
        XCTAssertTrue(plus.primaryButton.isHidden)
    }

    func testOptInSurvivesAFailedQuoteAndTheRowReturnsOnRetry() throws {
        let state = TorridBagState()
        state.setOptedIn(true)
        let (bag, _, card) = try loadedBag(state)
        card.applyQuoteResult(.success(try S.quote()))
        card.applyQuoteResult(.failure(.noData))
        XCTAssertEqual(amounts(bag.view, count: 3), ["$211.87", "$211.87"])

        card.applyQuoteResult(.success(try S.quote()))
        XCTAssertTrue(state.optedIn)
        XCTAssertEqual(amounts(bag.view, count: 3), ["$211.87", "$1.98", "$213.85"])
    }

    func testRejectedQuoteKeepsTheOptInButDropsTheRow() throws {
        let state = TorridBagState()
        state.setOptedIn(true)
        let (bag, _, card) = try loadedBag(state)
        card.applyQuoteResult(.success(try S.quote(status: "rejected")))
        XCTAssertTrue(state.optedIn)
        XCTAssertEqual(amounts(bag.view, count: 3), ["$211.87", "$211.87"])
    }

    func testLearnMoreWithAQuotePresentsTheInfoScreen() throws {
        let state = TorridBagState()
        let (bag, _, card) = try loadedBag(state)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = bag
        window.makeKeyAndVisible()
        card.applyQuoteResult(.success(try S.quote()))
        S.layOut(card)

        let learnMore = try XCTUnwrap(S.find(UIButton.self, id: "torrid.cart.learnMore", in: card))
        learnMore.simulateTap()
        XCTAssertNotNil(bag.presentedViewController)
    }

    func testCheckoutCheckboxWritesBackToTheHolderAndFlipsTheTotal() throws {
        let state = TorridBagState(quote: try S.quote())
        let checkout = TorridCheckoutViewController(state: state, loadsQuote: false)
        checkout.loadViewIfNeeded()
        checkout.viewWillAppear(false)
        let card = try XCTUnwrap(S.findAny(SeelWFPView.self, in: checkout.view))
        card.applyQuoteResult(.success(try S.quote()))
        let checkbox = try XCTUnwrap(S.find(UIButton.self, id: "torrid.checkout.checkbox", in: checkout.view))

        checkbox.simulateTap()
        XCTAssertTrue(state.optedIn)
        XCTAssertEqual(amounts(checkout.view, count: 3), ["$211.87", "$1.98", "$213.85"])

        checkbox.simulateTap()
        XCTAssertFalse(state.optedIn)
        XCTAssertEqual(amounts(checkout.view, count: 3), ["$211.87", "$211.87"])
    }

    func testInfoScreenOptInInAMixedCartLeavesTheCheckboxUnchecked() throws {
        let quote = try S.quote()
        let state = TorridBagState(quote: quote)
        state.apply(.mixedCart)
        let (checkout, card) = try loadedCheckout(state)
        card.applyQuoteResult(.success(quote))
        let checkbox = try XCTUnwrap(S.find(UIButton.self, id: "torrid.checkout.checkbox", in: checkout.view))

        _ = card.turnOnIfNeed(true)
        drainMainQueue()
        XCTAssertFalse(state.optedIn)
        XCTAssertEqual(checkbox.accessibilityValue, "unchecked")
    }

    func testSupersededRequestDoesNotClearTheNewerQuote() throws {
        let quote = try S.quote()
        let state = TorridBagState()
        state.setOptedIn(true)
        let (bag, _, card) = try loadedBag(state)
        let older = state.beginRequest()
        let newer = state.beginRequest()

        TorridQuoteLoader.finish(.success(quote), request: newer, state: state)
        card.applyQuoteResult(.success(quote))
        TorridQuoteLoader.finish(.failure(.cancelled), request: older, state: state)
        XCTAssertEqual(state.quotePrice, 1.98)
        XCTAssertEqual(amounts(bag.view, count: 3), ["$211.87", "$1.98", "$213.85"])
    }

    func testCheckoutSendsOneRequestAndTheReviewCardFollowsTheHolder() throws {
        let state = TorridBagState()
        state.setOptedIn(true)
        let (checkout, _) = try loadedCheckout(state)
        XCTAssertEqual(S.findAll(SeelWFPView.self, in: checkout.view).count, 1)
        let review = try XCTUnwrap(S.find(UIView.self, id: "torrid.checkout.review", in: checkout.view))
        XCTAssertTrue(review.isHidden)

        state.setQuote(try S.quote())
        XCTAssertFalse(review.isHidden)
        XCTAssertEqual(S.find(UILabel.self, id: "torrid.checkout.title", in: review)?.text, "Worry-Free Purchase® for $1.98")
        XCTAssertNil(S.find(UIButton.self, id: "torrid.checkout.checkbox", in: review))

        state.setQuote(nil)
        XCTAssertTrue(review.isHidden)
    }

    func testReviewCardIsHiddenUntilTheShopperOptsIn() throws {
        let state = TorridBagState(quote: try S.quote())
        let (checkout, _) = try loadedCheckout(state)
        let review = try XCTUnwrap(S.find(UIView.self, id: "torrid.checkout.review", in: checkout.view))
        XCTAssertTrue(review.isHidden)

        state.setOptedIn(true)
        XCTAssertFalse(review.isHidden)
        state.setOptedIn(false)
        XCTAssertTrue(review.isHidden)
    }

    func testCheckoutCardSitsAboveTheOrderSummary() throws {
        let (checkout, card) = try loadedCheckout(TorridBagState(quote: try S.quote()))
        let stack = try XCTUnwrap(card.superview as? UIStackView)
        let summaryLabel = try XCTUnwrap(S.find(UILabel.self, id: "torrid.summary.0", in: checkout.view))
        var summary: UIView = summaryLabel
        while let parent = summary.superview, parent !== stack { summary = parent }
        let order = stack.arrangedSubviews
        XCTAssertLessThan(try XCTUnwrap(order.firstIndex(of: card)), try XCTUnwrap(order.firstIndex(of: summary)))
    }

    func testReviewCardLearnMoreOpensTheInfoScreenOfTheCheckboxCard() throws {
        let quote = try S.quote()
        let state = TorridBagState(quote: quote)
        let (checkout, card) = try loadedCheckout(state)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = checkout
        window.makeKeyAndVisible()
        card.applyQuoteResult(.success(quote))
        let review = try XCTUnwrap(S.find(UIView.self, id: "torrid.checkout.review", in: checkout.view))
        let body = try XCTUnwrap(S.find(UILabel.self, id: "torrid.checkout.body", in: review))
        let action = try XCTUnwrap(body.accessibilityCustomActions?.first)

        _ = (action.target as? NSObject)?.perform(action.selector)
        XCTAssertNotNil(checkout.presentedViewController)
    }

    func testCoveredBagCardCannotOverwriteAChoiceMadeOnCheckout() throws {
        let quote = try S.quote()
        let state = TorridBagState(quote: quote)
        let (bag, _, bagCard) = try loadedBag(state)
        bag.viewWillDisappear(false)
        XCTAssertNil(bagCard.optedIn)

        let (checkout, checkoutCard) = try loadedCheckout(state)
        checkoutCard.applyQuoteResult(.success(quote))
        try XCTUnwrap(S.find(UIButton.self, id: "torrid.checkout.checkbox", in: checkout.view)).simulateTap()
        XCTAssertTrue(state.optedIn)

        bagCard.applyQuoteResult(.success(quote))
        XCTAssertTrue(state.optedIn)

        bag.viewWillAppear(false)
        XCTAssertNotNil(bagCard.optedIn)
    }

    func testScreenContentFillsTheWidthAndDoesNotScrollSideways() throws {
        let (bag, _, _) = try loadedBag(TorridBagState(quote: try S.quote()))
        bag.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        bag.view.layoutIfNeeded()
        let scroll = try XCTUnwrap(S.findAny(UIScrollView.self, in: bag.view))
        XCTAssertEqual(scroll.contentSize.width, 390, accuracy: 0.5)
        XCTAssertEqual(scroll.subviews.first { $0 is UIStackView }?.frame.width ?? 0, 358, accuracy: 0.5)
    }

    func testLeavingCheckoutMidRequestDoesNotLeaveTheBagLoading() throws {
        let quote = try S.quote()
        let state = TorridBagState()
        let (bag, _, bagCard) = try loadedBag(state)
        bagCard.applyQuoteResult(.success(quote))
        bag.viewWillDisappear(false)

        weak var popped: TorridCheckoutViewController?
        autoreleasepool {
            let checkout = TorridCheckoutViewController(state: state)
            checkout.loadViewIfNeeded()
            checkout.viewWillAppear(false)
            popped = checkout
            checkout.viewWillDisappear(false)
            XCTAssertTrue(state.isLoading)
        }
        XCTAssertNil(popped)
        XCTAssertFalse(state.isLoading)

        bag.viewWillAppear(false)
        _ = bagCard.turnOnIfNeed(true)
        drainMainQueue()
        XCTAssertTrue(state.optedIn)
        XCTAssertFalse(state.isLoading)
    }

    func testDroppingCheckoutMidRequestEndsItsRequest() throws {
        let quote = try S.quote()
        let state = TorridBagState()
        let (bag, _, bagCard) = try loadedBag(state)
        bagCard.applyQuoteResult(.success(quote))
        bag.viewWillDisappear(false)

        weak var dropped: TorridCheckoutViewController?
        autoreleasepool {
            let checkout = TorridCheckoutViewController(state: state)
            checkout.loadViewIfNeeded()
            checkout.viewWillAppear(false)
            dropped = checkout
            XCTAssertTrue(state.isLoading)
        }
        XCTAssertNil(dropped)
        XCTAssertFalse(state.isLoading)

        bag.viewWillAppear(false)
        _ = bagCard.turnOnIfNeed(true)
        drainMainQueue()
        XCTAssertTrue(state.optedIn)
        XCTAssertFalse(state.isLoading)
    }

    func testCoveredScreenCannotEndTheRequestOfTheScreenOnTop() throws {
        let state = TorridBagState()
        let newer = state.beginRequest()
        state.cancelRequest(newer - 1)
        XCTAssertTrue(state.isLoading)
        state.finishRequest(newer - 1, quote: nil)
        XCTAssertTrue(state.isLoading)
        state.finishRequest(newer, quote: try S.quote())
        XCTAssertFalse(state.isLoading)
        XCTAssertEqual(state.quotePrice, 1.98)
    }

    func testReviewCardShowsTheLoadingPlaceholderWhileCheckoutRequests() throws {
        let quote = try S.quote()
        let state = TorridBagState(quote: quote)
        state.setOptedIn(true)
        let (checkout, _) = try loadedCheckout(state)
        let review = try XCTUnwrap(S.find(UIView.self, id: "torrid.checkout.review", in: checkout.view))
        let title = try XCTUnwrap(S.find(UILabel.self, id: "torrid.checkout.title", in: review))
        let body = try XCTUnwrap(S.find(UILabel.self, id: "torrid.checkout.body", in: review))

        let request = state.beginRequest()
        XCTAssertFalse(review.isHidden)
        XCTAssertEqual(title.text, TorridTheme.make().checkoutPlusCopy.defaultProductName)
        XCTAssertNil(body.attributedText?.string.nilIfEmpty)

        state.finishRequest(request, quote: quote)
        XCTAssertEqual(title.text, "Worry-Free Purchase® for $1.98")
    }

    func testCancelledBackSwipeKeepsTheCheckoutResultThatLandedMidSwipe() throws {
        let repriced = try S.quote(price: "2.5")
        let cases: [(String, Result<QuotesResponse, NetworkError>, Double?)] = [
            ("fails", .failure(.noData), nil),
            ("reprices", .success(repriced), 2.5),
        ]
        for (name, result, price) in cases {
            let state = TorridBagState(quote: try S.quote())
            state.setOptedIn(true)
            let checkout = TorridCheckoutViewController(state: state)
            checkout.loadViewIfNeeded()
            checkout.viewWillAppear(false)
            let card = try XCTUnwrap(S.findAny(SeelWFPView.self, in: checkout.view))
            let request = try XCTUnwrap(state.pendingRequest)

            checkout.viewWillDisappear(false)
            TorridQuoteLoader.finish(result, request: request, state: state)
            card.applyQuoteResult(result)
            checkout.viewWillAppear(false)

            XCTAssertFalse(state.isLoading, name)
            XCTAssertEqual(state.quotePrice, price, name)
            XCTAssertTrue(state.optedIn, name)
            XCTAssertEqual(state.summaryRows.count, price == nil ? 2 : 3, name)
        }
    }

    func testCancelledAnswerForThePendingRequestKeepsLoadingAndTheQuote() throws {
        let state = TorridBagState(quote: try S.quote())
        let request = state.beginRequest()

        TorridQuoteLoader.finish(.failure(.cancelled), request: request, state: state)
        XCTAssertTrue(state.isLoading)
        XCTAssertEqual(state.quote?.price, 1.98)
    }

    func testBagCardFollowsTheHolderWhenTheQuoteChangesElsewhere() throws {
        let state = TorridBagState()
        let (bag, _, card) = try loadedBag(state)
        card.applyQuoteResult(.success(try S.quote()))
        let title = try XCTUnwrap(S.find(UILabel.self, id: "torrid.cart.title", in: card))
        XCTAssertTrue(title.text?.contains("$1.98") == true)

        state.setQuote(try S.quote(price: "2.50"))
        XCTAssertTrue(title.text?.contains("$2.50") == true)
        XCTAssertFalse(card.isHidden)

        state.setQuote(nil)
        XCTAssertTrue(card.isHidden)
        XCTAssertEqual(amounts(bag.view, count: 2), ["$211.87", "$211.87"])
    }

    func testSummaryAndReviewHeadingUseTheThemeTextColourInDarkMode() throws {
        let state = TorridBagState(quote: try S.quote())
        state.setOptedIn(true)
        let (checkout, _) = try loadedCheckout(state)
        let dark = UITraitCollection(userInterfaceStyle: .dark)
        let expected = TorridTheme.make().colors.textPrimary.resolvedColor(with: dark)

        for index in 0..<3 {
            let amount = try XCTUnwrap(S.find(UILabel.self, id: "torrid.summary.\(index)", in: checkout.view))
            XCTAssertEqual(amount.textColor.resolvedColor(with: dark), expected)
        }
        let heading = try XCTUnwrap(S.findAll(UILabel.self, in: checkout.view).first { $0.text == "Review" })
        XCTAssertEqual(heading.textColor.resolvedColor(with: dark), expected)
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

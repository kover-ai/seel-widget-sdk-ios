import XCTest
import UIKit
import ExampleTemplate
@testable import SeelWidget

@MainActor
final class TorridBagViewControllerTests: XCTestCase {

    private typealias S = TemplateTestSupport

    private func loadedBag(_ state: TorridBagState, navigations: @escaping (TorridBagState) -> Void) -> (TorridBagViewController, SeelCheckoutPlusView) {
        let bag = TorridBagViewController(state: state)
        bag.navigate = navigations
        bag.loadViewIfNeeded()
        bag.viewWillAppear(false)
        let plus = S.findAny(SeelCheckoutPlusView.self, in: bag.view)
        return (bag, plus!)
    }

    func testCheckoutPlusTapOptsInAndNavigatesOnce() throws {
        let state = TorridBagState()
        var navigations = 0
        let (_, plus) = loadedBag(state) { _ in navigations += 1 }
        XCTAssertFalse(state.optedIn)

        plus.primaryButton.simulateTap()
        XCTAssertTrue(state.optedIn)
        XCTAssertEqual(navigations, 1)
    }

    func testCheckoutTapOptsOutAndNavigatesOnce() throws {
        let state = TorridBagState()
        state.apply(.optedIn)
        var navigations = 0
        let (_, plus) = loadedBag(state) { _ in navigations += 1 }

        plus.secondaryButton.simulateTap()
        XCTAssertFalse(state.optedIn)
        XCTAssertEqual(navigations, 1)
    }

    func testBagShowsTheWorryFreeRowOnlyAfterOptIn() throws {
        let state = TorridBagState()
        let (bag, _) = loadedBag(state) { _ in }
        func summaryAmounts() -> [String] {
            (0..<3).compactMap { S.find(UILabel.self, id: "torrid.summary.\($0)", in: bag.view)?.text }
        }
        XCTAssertEqual(summaryAmounts(), ["$211.87", "$211.87"])
        state.setOptedIn(true)
        XCTAssertEqual(summaryAmounts(), ["$211.87", "$1.98", "$213.85"])
    }

    func testCheckoutCheckboxWritesBackToTheHolderAndFlipsTheTotal() throws {
        let state = TorridBagState()
        let checkout = TorridCheckoutViewController(state: state)
        checkout.loadViewIfNeeded()
        checkout.viewWillAppear(false)
        let checkbox = try XCTUnwrap(S.find(UIButton.self, id: "torrid.checkout.checkbox", in: checkout.view))

        checkbox.simulateTap()
        XCTAssertTrue(state.optedIn)
        XCTAssertEqual(S.find(UILabel.self, id: "torrid.summary.2", in: checkout.view)?.text, "$213.85")

        checkbox.simulateTap()
        XCTAssertFalse(state.optedIn)
        XCTAssertNil(S.find(UILabel.self, id: "torrid.summary.2", in: checkout.view))
    }
}

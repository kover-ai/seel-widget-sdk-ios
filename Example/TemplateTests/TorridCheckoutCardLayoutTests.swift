import XCTest
import UIKit
import ExampleTemplate
@testable import SeelWidget

@MainActor
final class TorridCheckoutCardLayoutTests: XCTestCase {

    private typealias S = TemplateTestSupport

    private func renderedCard(_ mode: TorridCheckoutCardLayout.Mode) throws -> (SeelWFPView, ActionSpyProvider) {
        let spy = ActionSpyProvider(TorridCheckoutCardLayout(mode: mode))
        let view = S.host(spy)
        view.applyQuoteResult(.success(try S.quote()))
        S.layOut(view)
        return (view, spy)
    }

    func testCheckboxIsATappableButtonWithAtLeast44Points() throws {
        let (view, _) = try renderedCard(.checkbox)
        let checkbox = try XCTUnwrap(S.find(UIButton.self, id: "torrid.checkout.checkbox", in: view))
        XCTAssertGreaterThanOrEqual(checkbox.frame.width, 44)
        XCTAssertGreaterThanOrEqual(checkbox.frame.height, 44)
        XCTAssertTrue(checkbox.accessibilityTraits.contains(.button))
    }

    func testCheckboxTapFlipsTheAccessibilityValueAndReportsTheToggle() throws {
        let (view, spy) = try renderedCard(.checkbox)
        let checkbox = try XCTUnwrap(S.find(UIButton.self, id: "torrid.checkout.checkbox", in: view))
        let start = checkbox.accessibilityValue

        checkbox.sendActions(for: .touchUpInside)
        let afterFirst = checkbox.accessibilityValue
        checkbox.sendActions(for: .touchUpInside)

        XCTAssertEqual(Set([start, afterFirst]), ["checked", "unchecked"])
        XCTAssertEqual(checkbox.accessibilityValue, start)
        XCTAssertEqual(spy.toggles.count, 2)
        XCTAssertNotEqual(spy.toggles[0], spy.toggles[1])
        XCTAssertEqual(spy.toggles[0], afterFirst == "checked")
    }

    func testReadOnlyModeHasNoCheckbox() throws {
        let (view, _) = try renderedCard(.readOnly)
        XCTAssertNil(S.find(UIButton.self, id: "torrid.checkout.checkbox", in: view))
        XCTAssertFalse(view.allSubviews.contains { $0 is UIButton })
    }

    func testBodyIsTheFirstCoverageLineWithAnInlineLearnMore() throws {
        for mode in [TorridCheckoutCardLayout.Mode.checkbox, .readOnly] {
            let (view, _) = try renderedCard(mode)
            let body = try XCTUnwrap(S.find(UILabel.self, id: "torrid.checkout.body", in: view))
            XCTAssertEqual(body.text, "Covers shipping mishaps (lost, stolen, and damaged packages), free returns, and extended return windows. Learn more")
            XCTAssertEqual(S.find(UILabel.self, id: "torrid.checkout.title", in: view)?.text, "Worry-Free Purchase® for $1.98")
            XCTAssertNotNil(S.find(UILabel.self, id: "torrid.poweredBy", in: view))

            XCTAssertTrue(body.isUserInteractionEnabled)
            XCTAssertEqual(body.gestureRecognizers?.count, 1)
        }
    }

    func testHiddenForARejectedQuote() throws {
        let view = S.host(TorridCheckoutCardLayout(mode: .checkbox))
        view.applyQuoteResult(.success(try S.quote(status: "rejected")))
        XCTAssertTrue(view.isHidden)
    }
}

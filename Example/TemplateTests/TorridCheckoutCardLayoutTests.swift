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

    func testCardGeometryMatchesFigma() throws {
        let (view, _) = try renderedCard(.checkbox)
        let indicator = try XCTUnwrap(S.find(UIView.self, id: "torrid.checkout.checkbox.indicator", in: view))
        let title = try XCTUnwrap(S.find(UILabel.self, id: "torrid.checkout.title", in: view))
        let box = indicator.convert(indicator.bounds, to: view)
        let titleFrame = title.convert(title.bounds, to: view)
        XCTAssertEqual(box.minX, 12, accuracy: 0.5)
        XCTAssertEqual(titleFrame.minX - box.maxX, 10, accuracy: 0.5)
        XCTAssertEqual(box.minY, titleFrame.minY, accuracy: 0.5)
        let powered = try XCTUnwrap(S.find(UILabel.self, id: "torrid.poweredBy", in: view))
        XCTAssertEqual(powered.font.pointSize, 9)

        let (readOnly, _) = try renderedCard(.readOnly)
        let readOnlyTitle = try XCTUnwrap(S.find(UILabel.self, id: "torrid.checkout.title", in: readOnly))
        XCTAssertEqual(readOnlyTitle.convert(readOnlyTitle.bounds, to: readOnly).minX, 12, accuracy: 0.5)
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
        view.setToggleState(true)
        XCTAssertEqual(checkbox.accessibilityValue, "checked")

        checkbox.simulateTap()
        XCTAssertEqual(checkbox.accessibilityValue, "unchecked")
        checkbox.simulateTap()
        XCTAssertEqual(checkbox.accessibilityValue, "checked")
        XCTAssertEqual(spy.toggles, [false, true])
    }

    func testCheckboxIgnoresTapsWithoutAQuoteOrWhileLoading() throws {
        let spy = ActionSpyProvider(TorridCheckoutCardLayout(mode: .checkbox))
        let view = S.host(spy)
        let checkbox = try XCTUnwrap(S.find(UIButton.self, id: "torrid.checkout.checkbox", in: view))
        XCTAssertFalse(checkbox.isEnabled)
        checkbox.simulateTap()
        XCTAssertEqual(spy.toggles, [])

        let quote = try S.quote()
        let layout = TorridCheckoutCardLayout(mode: .checkbox)
        let container = UIView()
        layout.buildLayout(in: container, actions: WFPWidgetLayoutActions(
            onInfoTapped: {}, onToggleChanged: { _ in XCTFail("tap while loading reached the SDK") }, onDisabledTapped: {}))
        layout.updateLayout(in: container, data: WFPWidgetLayoutData(
            quoteResponse: quote, loading: true, toggleStyle: .switchStyle, toggleIsOn: false,
            normalBackgroundColor: .white, selectedBackgroundColor: .white,
            disabledBackgroundColor: .white, showDisclaimer: false))
        let loadingCheckbox = try XCTUnwrap(S.find(UIButton.self, id: "torrid.checkout.checkbox", in: container))
        XCTAssertFalse(loadingCheckbox.isEnabled)
        loadingCheckbox.simulateTap()
        XCTAssertEqual(loadingCheckbox.accessibilityValue, "unchecked")

        view.applyQuoteResult(.success(quote))
        XCTAssertTrue(checkbox.isEnabled)
        checkbox.simulateTap()
        XCTAssertEqual(spy.toggles.count, 1)
    }

    func testCheckboxIndicatorIsAccentFilledOnlyWhenChecked() throws {
        let (view, _) = try renderedCard(.checkbox)
        let indicator = try XCTUnwrap(S.find(UIView.self, id: "torrid.checkout.checkbox.indicator", in: view))
        let accent = TorridTheme.make().colors.accent
        view.setToggleState(true)
        XCTAssertEqual(indicator.backgroundColor, accent)
        view.setToggleState(false)
        XCTAssertNotEqual(indicator.backgroundColor, accent)
        XCTAssertEqual(indicator.backgroundColor, .white)
    }

    func testCheckboxMirrorsTheHostToggleState() throws {
        let (view, _) = try renderedCard(.checkbox)
        let checkbox = try XCTUnwrap(S.find(UIButton.self, id: "torrid.checkout.checkbox", in: view))
        view.setToggleState(false)
        XCTAssertEqual(checkbox.accessibilityValue, "unchecked")
        view.setToggleState(true)
        XCTAssertEqual(checkbox.accessibilityValue, "checked")
    }

    func testCheckboxMirrorsToggleStateEvenWithoutAQuote() {
        let layout = TorridCheckoutCardLayout(mode: .checkbox)
        let container = UIView()
        layout.buildLayout(in: container, actions: WFPWidgetLayoutActions(
            onInfoTapped: {}, onToggleChanged: { _ in }, onDisabledTapped: {}))
        func update(_ isOn: Bool) {
            layout.updateLayout(in: container, data: WFPWidgetLayoutData(
                quoteResponse: nil, loading: true, toggleStyle: .switchStyle, toggleIsOn: isOn,
                normalBackgroundColor: .white, selectedBackgroundColor: .white,
                disabledBackgroundColor: .white, showDisclaimer: true))
        }
        let checkbox = S.find(UIButton.self, id: "torrid.checkout.checkbox", in: container)
        update(true)
        XCTAssertEqual(checkbox?.accessibilityValue, "checked")
        update(false)
        XCTAssertEqual(checkbox?.accessibilityValue, "unchecked")
    }

    func testLearnMoreAccessibilityActionCallsTheInfoAction() throws {
        let (view, spy) = try renderedCard(.checkbox)
        let body = try XCTUnwrap(S.find(UILabel.self, id: "torrid.checkout.body", in: view))
        let action = try XCTUnwrap(body.accessibilityCustomActions?.first)
        XCTAssertEqual(action.name, "Learn more")
        let target = try XCTUnwrap(action.target as? NSObject)
        // The selector returns a Bool, not an object, so the perform result must not be dereferenced.
        _ = target.perform(action.selector)
        XCTAssertEqual(spy.infoTaps, 1)
    }

    func testLearnMoreTargetIsAtLeast44PointsWithOneLineOfCopy() throws {
        let long = "Covers shipping mishaps (lost, stolen, and damaged packages), free returns, and extended return windows."
        let json = TorridFixtures.quoteJSON.replacingOccurrences(of: long, with: "Covers mishaps.")
        let quote = try JSONDecoder().decode(QuotesResponse.self, from: Data(json.utf8))
        for mode in [TorridCheckoutCardLayout.Mode.checkbox, .readOnly] {
            let view = S.host(TorridCheckoutCardLayout(mode: mode))
            view.applyQuoteResult(.success(quote))
            S.layOut(view)
            let body = try XCTUnwrap(S.find(UILabel.self, id: "torrid.checkout.body", in: view))
            XCTAssertEqual(body.text, "Covers mishaps. Learn\u{00A0}more")
            XCTAssertGreaterThanOrEqual(body.frame.height, 44)
        }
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
            XCTAssertEqual(body.text, "Covers shipping mishaps (lost, stolen, and damaged packages), free returns, and extended return windows. Learn\u{00A0}more")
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

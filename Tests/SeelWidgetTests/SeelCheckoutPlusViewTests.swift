import XCTest
import UIKit
@testable import SeelWidget

@MainActor
final class SeelCheckoutPlusViewTests: XCTestCase {

    private func makeState(
        price: Double? = 1.98,
        loading: Bool = false,
        eligible: Bool = true,
        reason: String? = nil,
        optedIn: Bool = false
    ) -> SeelCheckoutPlusState {
        SeelCheckoutPlusState(
            subtotal: 211.87, currency: "USD", quotePrice: price, isLoading: loading,
            productName: "Worry-Free Purchase®", optedIn: optedIn, isEligible: eligible, ineligibleReason: reason)
    }

    private func makeView(_ state: SeelCheckoutPlusState, theme: SeelTheme = .default) -> SeelCheckoutPlusView {
        var theme = theme
        theme.checkoutPlusCopy = SeelCheckoutPlusCopy(
            primaryTitle: "CHECKOUT+ | {total}",
            primarySubtitle: "{subtotal} + {price} {name}",
            disabledTitle: "CHECKOUT+",
            secondaryTitle: "CHECKOUT | {subtotal}")
        let view = SeelCheckoutPlusView(theme: theme)
        view.state = state
        layout(view)
        return view
    }

    private func layout(_ view: SeelCheckoutPlusView) {
        let fitted = view.systemLayoutSizeFitting(
            CGSize(width: 390, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel)
        view.frame = CGRect(x: 0, y: 0, width: 390, height: fitted.height)
        view.layoutIfNeeded()
    }

    func testRule2HidesCheckoutPlusAndKeepsCheckoutVisible() {
        let view = makeView(makeState(price: nil))
        XCTAssertTrue(view.primaryButton.isHidden)
        XCTAssertFalse(view.secondaryButton.isHidden)
    }

    func testRule3DisabledCheckoutPlusFiresNoCallback() {
        let view = makeView(makeState(eligible: false, reason: "Only when all items ship"))
        var plusTaps = 0
        view.onCheckoutPlus = { plusTaps += 1 }
        XCTAssertFalse(view.primaryButton.isEnabled)
        view.primaryButton.simulateTap()
        XCTAssertEqual(plusTaps, 0)
    }

    func testRule1LoadingShowsSpinnerAndFiresNoCallback() {
        let view = makeView(makeState(price: nil, loading: true))
        var plusTaps = 0
        view.onCheckoutPlus = { plusTaps += 1 }
        XCTAssertFalse(view.primaryButton.isHidden)
        XCTAssertTrue(view.spinner.isAnimating)
        XCTAssertFalse(view.spinner.isHidden)
        view.primaryButton.simulateTap()
        XCTAssertEqual(plusTaps, 0)
        XCTAssertEqual(view.primaryButton.accessibilityValue, "Loading")
        XCTAssertEqual(view.primaryButton.accessibilityLabel, "CHECKOUT+")
    }

    func testRule4TapFiresCheckoutPlusOncePerTap() {
        let view = makeView(makeState())
        var plusTaps = 0
        var checkoutTaps = 0
        view.onCheckoutPlus = { plusTaps += 1 }
        view.onCheckout = { checkoutTaps += 1 }
        view.primaryButton.simulateTap()
        XCTAssertEqual(plusTaps, 1)
        XCTAssertEqual(checkoutTaps, 0)
        XCTAssertFalse(view.spinner.isAnimating)
    }

    func testCheckoutFiresOnceInEveryRule() {
        let states = [
            makeState(price: nil, loading: true),
            makeState(price: nil),
            makeState(eligible: false),
            makeState(),
        ]
        for state in states {
            let view = makeView(state)
            var taps = 0
            view.onCheckout = { taps += 1 }
            XCTAssertTrue(view.secondaryButton.isEnabled)
            view.secondaryButton.simulateTap()
            XCTAssertEqual(taps, 1)
        }
    }

    func testEachButtonIsAtLeast44ptTallAt390Width() {
        let view = makeView(makeState())
        XCTAssertEqual(view.bounds.width, 390)
        XCTAssertGreaterThanOrEqual(view.primaryButton.frame.height, 44)
        XCTAssertGreaterThanOrEqual(view.secondaryButton.frame.height, 44)
    }

    func testHiddenCheckoutPlusCollapsesWithoutARequiredVerticalRule() {
        let view = makeView(makeState())
        view.state = makeState(price: nil)
        layout(view)
        XCTAssertEqual(view.primaryButton.frame.height, 0)
        XCTAssertGreaterThanOrEqual(view.secondaryButton.frame.height, 44)
        let vertical: [NSLayoutConstraint.Attribute] = [.top, .bottom, .height]
        // UIKit's intrinsic-size constraint yields under hugging and compression resistance, so only added rules count.
        let added = view.primaryButton.constraints.filter { String(describing: type(of: $0)) != "NSContentSizeLayoutConstraint" }
        let rigid = added.filter {
            vertical.contains($0.firstAttribute) && $0.priority == .required && $0.constant != 0
        }
        XCTAssertEqual(rigid, [])

        view.state = makeState()
        layout(view)
        XCTAssertGreaterThanOrEqual(view.primaryButton.frame.height, 44)
    }

    func testAccessibilityLabelJoinsTitleAndSubtitle() {
        let view = makeView(makeState())
        XCTAssertEqual(view.primaryButton.accessibilityLabel, "CHECKOUT+ | $213.85, $211.87 + $1.98 Worry-Free Purchase®")
        XCTAssertEqual(view.secondaryButton.accessibilityLabel, "CHECKOUT | $211.87")
    }

    func testAccessibilityLabelIsTitleAloneWithoutSubtitle() {
        var theme = SeelTheme.default
        theme.checkoutPlusCopy = SeelCheckoutPlusCopy(primaryTitle: "Go {name}", primarySubtitle: nil)
        let view = SeelCheckoutPlusView(theme: theme)
        view.state = makeState()
        XCTAssertEqual(view.primaryButton.accessibilityLabel, "Go Worry-Free Purchase®")
    }

    func testDisabledPrimaryHasNotEnabledTraitAndEnabledDoesNot() {
        let disabled = makeView(makeState(eligible: false))
        XCTAssertTrue(disabled.primaryButton.accessibilityTraits.contains(.notEnabled))
        let enabled = makeView(makeState())
        XCTAssertFalse(enabled.primaryButton.accessibilityTraits.contains(.notEnabled))
    }

    func testOptedInAddsSelectedTrait() {
        XCTAssertTrue(makeView(makeState(optedIn: true)).primaryButton.accessibilityTraits.contains(.selected))
        XCTAssertFalse(makeView(makeState(optedIn: false)).primaryButton.accessibilityTraits.contains(.selected))
    }

    func testSettingThemeReRendersColours() {
        let view = makeView(makeState())
        XCTAssertEqual(view.primaryButton.backgroundColor, SeelTheme.default.colors.primaryButtonBackground)

        var branded = SeelTheme.default
        branded.colors.primaryButtonBackground = UIColor(hex: "#222222")
        branded.colors.disabledButtonBackground = UIColor(hex: "#707070")
        view.theme = branded
        XCTAssertEqual(view.primaryButton.backgroundColor, UIColor(hex: "#222222"))

        view.state = makeState(eligible: false)
        XCTAssertEqual(view.primaryButton.backgroundColor, UIColor(hex: "#707070"))
    }

    private func secondaryTitleLabel(_ view: SeelCheckoutPlusView) -> UILabel? {
        view.secondaryButton.subviews.compactMap { $0 as? UILabel }.first
    }

    func testSecondaryTakesPrimaryColoursWhenCheckoutPlusIsHidden() {
        let colors = SeelTheme.default.colors
        let view = makeView(makeState(price: nil))
        XCTAssertEqual(view.secondaryButton.backgroundColor, colors.primaryButtonBackground)
        XCTAssertEqual(view.secondaryButton.layer.borderColor, colors.primaryButtonBackground.cgColor)
        XCTAssertEqual(secondaryTitleLabel(view)?.textColor, colors.primaryButtonText)
    }

    func testSecondaryTakesPrimaryColoursWhenCheckoutPlusIsDisabledNotLoading() {
        let colors = SeelTheme.default.colors
        let view = makeView(makeState(eligible: false, reason: "Only when all items ship"))
        XCTAssertEqual(view.secondaryButton.backgroundColor, colors.primaryButtonBackground)
        XCTAssertEqual(secondaryTitleLabel(view)?.textColor, colors.primaryButtonText)
    }

    func testSecondaryColoursFollowTheStateBothWaysOnOneView() {
        let colors = SeelTheme.default.colors
        let view = makeView(makeState())
        view.state = makeState(eligible: false, reason: "Only when all items ship")
        XCTAssertEqual(view.secondaryButton.backgroundColor, colors.primaryButtonBackground)
        view.state = makeState()
        XCTAssertEqual(view.secondaryButton.backgroundColor, colors.secondaryButtonBackground)
        XCTAssertEqual(view.secondaryButton.layer.borderColor, colors.secondaryButtonBorder.cgColor)
        XCTAssertEqual(secondaryTitleLabel(view)?.textColor, colors.secondaryButtonText)
    }

    func testSecondaryKeepsSecondaryColoursWhileLoadingAndWhenEnabled() {
        let colors = SeelTheme.default.colors
        for state in [makeState(price: nil, loading: true), makeState()] {
            let view = makeView(state)
            XCTAssertEqual(view.secondaryButton.backgroundColor, colors.secondaryButtonBackground)
            XCTAssertEqual(view.secondaryButton.layer.borderColor, colors.secondaryButtonBorder.cgColor)
            XCTAssertEqual(secondaryTitleLabel(view)?.textColor, colors.secondaryButtonText)
        }
    }
}

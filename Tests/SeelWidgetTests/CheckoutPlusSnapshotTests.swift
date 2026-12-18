import XCTest
import UIKit
@testable import SeelWidget

@MainActor
final class CheckoutPlusSnapshotTests: XCTestCase {

    private func state(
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

    // Opaque white so the PNG is not transparent; padding mirrors the 16pt screen margins the buttons sit in.
    private func snapshot(_ name: String, theme: SeelTheme, state: SeelCheckoutPlusState) {
        let plus = SeelCheckoutPlusView(theme: theme)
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
        SnapshotLog.emit(name: name, view: host)
    }

    func testSnapshotDefaultEnabled() {
        snapshot("checkout-plus-default", theme: .default, state: state())
    }
}

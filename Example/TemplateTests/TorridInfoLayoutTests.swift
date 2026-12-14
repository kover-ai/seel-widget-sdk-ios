import XCTest
import UIKit
@testable import ExampleTemplate
@testable import SeelWidget

@MainActor
final class TorridInfoLayoutTests: XCTestCase {

    private func build(size: CGSize = CGSize(width: 390, height: 844), actions: WFPInfoLayoutActions? = nil) throws -> UIViewController {
        let controller = UIViewController()
        controller.loadViewIfNeeded()
        let noop = {}
        TorridInfoLayout().buildLayout(
            in: controller,
            quoteResponse: try TorridFixtures.quote(),
            actions: actions ?? WFPInfoLayoutActions(onClose: noop, onOptIn: noop, onNoNeed: noop, onPrivacyPolicy: noop, onTerms: noop))
        controller.view.frame = CGRect(origin: .zero, size: size)
        controller.view.layoutIfNeeded()
        return controller
    }

    private func all<T: UIView>(_ type: T.Type, in view: UIView) -> [T] {
        var found: [T] = []
        func walk(_ v: UIView) {
            if let match = v as? T { found.append(match) }
            v.subviews.forEach(walk)
        }
        walk(view)
        return found
    }

    func testPresentsOverFullScreenSoTheHostScreenStaysAlive() {
        XCTAssertEqual(TorridInfoLayout().preferredPresentationStyle, .overFullScreen)
    }

    func testCardSitsInsideTheScreenAndStaysOnASmallPhone() throws {
        for size in [CGSize(width: 390, height: 844), CGSize(width: 320, height: 480)] {
            let view = try build(size: size).view!
            let card = try XCTUnwrap(view.subviews.last)
            XCTAssertGreaterThan(card.frame.minX, 0)
            XCTAssertLessThan(card.frame.maxX, view.bounds.width)
            XCTAssertGreaterThanOrEqual(card.frame.minY, 0)
            XCTAssertLessThanOrEqual(card.frame.maxY, view.bounds.height)
        }
    }

    func testCloseControlIsLabelledAndAtLeast44pt() throws {
        let view = try build().view!
        let close = try XCTUnwrap(all(UIButton.self, in: view).first { $0.accessibilityLabel == "Close" })
        XCTAssertGreaterThanOrEqual(close.bounds.width, 44)
        XCTAssertGreaterThanOrEqual(close.bounds.height, 44)
    }

    func testCloseBackdropAndFooterLinksReachTheHostButTheCardBodyDoesNotDismiss() throws {
        var calls: [String] = []
        let actions = WFPInfoLayoutActions(
            onClose: { calls.append("close") }, onOptIn: {}, onNoNeed: {},
            onPrivacyPolicy: { calls.append("privacy") }, onTerms: { calls.append("terms") })
        let controller = try build(actions: actions)
        let view = controller.view!

        try XCTUnwrap(all(UIButton.self, in: view).first { $0.accessibilityLabel == "Close" }).simulateTap()
        let backdrop = try XCTUnwrap(view.subviews.first as? UIButton)
        backdrop.simulateTap()
        let links = all(UIButton.self, in: view).filter { $0.attributedTitle(for: .normal)?.string.isEmpty == false }
        try XCTUnwrap(links.first { $0.attributedTitle(for: .normal)?.string == "Privacy Policy" }).simulateTap()
        try XCTUnwrap(links.first { $0.attributedTitle(for: .normal)?.string == "Terms of Service" }).simulateTap()
        XCTAssertEqual(calls, ["close", "close", "privacy", "terms"])

        let card = try XCTUnwrap(view.subviews.last)
        XCTAssertNotEqual(view.hitTest(CGPoint(x: card.frame.midX, y: card.frame.midY), with: nil), backdrop)
    }

    func testShowsTheTorridHeaderCoveredRowsTilesAndAttribution() throws {
        let view = try build().view!
        var texts = all(UILabel.self, in: view).map { $0.text ?? $0.attributedText?.string ?? "" }
        texts += all(UIButton.self, in: view).compactMap { $0.attributedTitle(for: .normal)?.string }
        for expected in ["TORRID", "We've got you covered for complete peace of mind.", "What's covered", "Defective",
                         "Not delivered", "Significantly delayed", "Free return shipping", "Extended returns",
                         "Instant resolution", "24/7 support", "Powered by Seel"] {
            XCTAssertTrue(texts.contains(expected), "missing \(expected) in \(texts)")
        }
    }
}

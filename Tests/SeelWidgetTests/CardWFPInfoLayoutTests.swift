import XCTest
import UIKit
@testable import SeelWidget

@MainActor
final class CardWFPInfoLayoutTests: XCTestCase {

    private func quote() throws -> QuotesResponse {
        let json = #"{"quote_id":"q_1","type":"seel-wfp","price":1.98,"currency":"USD","status":"accepted"}"#
        return try JSONDecoder().decode(QuotesResponse.self, from: Data(json.utf8))
    }

    private func laidOut(_ size: CGSize = CGSize(width: 390, height: 844)) throws -> SeelWFPInfoViewController {
        let controller = SeelWFPInfoViewController(quoteResponse: try quote(), layoutProvider: CardWFPInfoLayout())
        controller.loadViewIfNeeded()
        controller.view.frame = CGRect(origin: .zero, size: size)
        controller.view.layoutIfNeeded()
        return controller
    }

    private func buttons(in view: UIView) -> [UIButton] {
        var found: [UIButton] = []
        func walk(_ v: UIView) {
            if let b = v as? UIButton { found.append(b) }
            v.subviews.forEach(walk)
        }
        walk(view)
        return found
    }

    func testPresentsOverFullScreenSoTheHostScreenStaysAlive() {
        XCTAssertEqual(CardWFPInfoLayout().preferredPresentationStyle, .overFullScreen)
    }

    func testCardSizesToItsContentAndSitsInsideTheScreen() throws {
        let view = try laidOut().view!
        let card = try XCTUnwrap(view.subviews.last)
        XCTAssertLessThan(card.frame.height, view.bounds.height)
        XCTAssertGreaterThan(card.frame.minX, 0)
        XCTAssertLessThan(card.frame.maxX, view.bounds.width)
        XCTAssertGreaterThan(card.frame.minY, 0)
        XCTAssertLessThan(card.frame.maxY, view.bounds.height)
    }

    func testCardStaysOnScreenOnASmallPhone() throws {
        let view = try laidOut(CGSize(width: 320, height: 480)).view!
        let card = try XCTUnwrap(view.subviews.last)
        XCTAssertGreaterThanOrEqual(card.frame.minY, 0)
        XCTAssertLessThanOrEqual(card.frame.maxY, view.bounds.height)
    }

    func testCloseControlIsLabelledAndAtLeast44pt() throws {
        let view = try laidOut().view!
        let close = try XCTUnwrap(buttons(in: view).first { $0.accessibilityLabel == "Close" })
        XCTAssertGreaterThanOrEqual(close.bounds.width, 44)
        XCTAssertGreaterThanOrEqual(close.bounds.height, 44)
    }

    func testCloseAndBackdropDismissButTheCardBodyDoesNot() throws {
        var closes = 0
        let provider = CardWFPInfoLayout()
        let controller = UIViewController()
        controller.loadViewIfNeeded()
        let actions = WFPInfoLayoutActions(
            onClose: { closes += 1 }, onOptIn: {}, onNoNeed: {}, onPrivacyPolicy: {}, onTerms: {})
        provider.buildLayout(in: controller, quoteResponse: try quote(), actions: actions)
        controller.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        controller.view.layoutIfNeeded()

        let close = try XCTUnwrap(buttons(in: controller.view).first { $0.accessibilityLabel == "Close" })
        close.simulateTap()
        XCTAssertEqual(closes, 1)

        let backdrop = try XCTUnwrap(controller.view.subviews.first as? UIButton)
        backdrop.simulateTap()
        XCTAssertEqual(closes, 2)
        let card = try XCTUnwrap(controller.view.subviews.last)
        XCTAssertNotEqual(controller.view.hitTest(CGPoint(x: card.frame.midX, y: card.frame.midY), with: nil), backdrop)
    }
}

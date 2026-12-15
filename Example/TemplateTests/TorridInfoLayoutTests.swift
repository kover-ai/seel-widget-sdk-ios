import XCTest
import UIKit
@testable import ExampleTemplate
@testable import SeelWidget

@MainActor
final class TorridInfoLayoutTests: XCTestCase {

    private typealias Layout = TorridInfoLayout

    private func quote(coverage: [String]?) throws -> QuotesResponse {
        var list = "null"
        if let coverage {
            list = String(decoding: try JSONSerialization.data(withJSONObject: coverage), as: UTF8.self)
        }
        let json = """
        {"quote_id":"q_1","type":"seel-wfp","price":1.98,"currency":"USD","status":"accepted",
         "extra_info":{"widget_title":"Worry-Free Purchase","coverage_details_text":\(list)}}
        """
        return try JSONDecoder().decode(QuotesResponse.self, from: Data(json.utf8))
    }

    private func texts(_ controller: UIViewController) -> [String] {
        all(UILabel.self, in: controller.view).map { $0.text ?? $0.attributedText?.string ?? "" }
    }

    private func build(size: CGSize = CGSize(width: 390, height: 844), actions: WFPInfoLayoutActions? = nil,
                       quote override: QuotesResponse? = nil) throws -> UIViewController {
        let controller = UIViewController()
        controller.loadViewIfNeeded()
        let noop = {}
        TorridInfoLayout().buildLayout(
            in: controller,
            quoteResponse: try override ?? TorridFixtures.quote(),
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

    func testServerRowsStartAtIndexOneAndNeverRepeatTheCheckoutCardBody() {
        let rows = Layout.coveredRows(from: ["Body for the checkout card", "Free returns\nFee is waived.", "Lost parcels\nWe refund or reship."])
        XCTAssertEqual(rows, [
            Layout.CoveredRow(symbol: "shippingbox", title: "Free returns", text: "Fee is waived."),
            Layout.CoveredRow(symbol: "mappin.and.ellipse", title: "Lost parcels", text: "We refund or reship."),
        ])
    }

    func testMissingEmptyAndSingleEntryListsUseTheCodeFallback() throws {
        let fallback = Layout.coveredRows(from: nil)
        XCTAssertEqual(fallback.map(\.title), ["Defective", "Not delivered", "Significantly delayed", "Free return shipping", "Extended returns"])
        XCTAssertEqual(Layout.coveredRows(from: []), fallback)
        XCTAssertEqual(Layout.coveredRows(from: ["Only the checkout card body"]), fallback)
        let fixture = try TorridFixtures.quote()
        XCTAssertEqual(fixture.extraInfo?.coverageDetailsText?.count, 1)
        XCTAssertEqual(Layout.coveredRows(from: fixture.extraInfo?.coverageDetailsText), fallback)
    }

    func testMalformedEntriesAreSkippedAndTheRestKeepTheirOrder() {
        let rows = Layout.coveredRows(from: [
            "Body", "No newline at all", "\nCaption without a title", "Title without a caption\n", "  \n  ",
            "  Spaced title \n  Spaced caption  ", "Second\nLine one\nLine two",
        ])
        XCTAssertEqual(rows.map(\.title), ["Spaced title", "Second"])
        XCTAssertEqual(rows.map(\.text), ["Spaced caption", "Line one\nLine two"])
        XCTAssertEqual(rows.map(\.symbol), ["shippingbox", "mappin.and.ellipse"])
    }

    func testAWellFormedIndexZeroEntryIsNeverShownAsARow() {
        XCTAssertEqual(Layout.coveredRows(from: ["Zero\nZcap", "A\nB"]).map(\.title), ["A"])
    }

    func testAllMalformedEntriesFallBack() {
        XCTAssertEqual(Layout.coveredRows(from: ["Body", "no newline", "\nonly caption", "only title\n"]), Layout.coveredRows(from: nil))
    }

    func testRowsBeyondTheSymbolListGetTheGenericSymbol() {
        let entries = ["Body"] + (1...7).map { "Row \($0)\nCaption \($0)" }
        let rows = Layout.coveredRows(from: entries)
        XCTAssertEqual(rows.count, 7)
        XCTAssertEqual(rows.map(\.symbol), ["shippingbox", "mappin.and.ellipse", "clock", "box.truck", "calendar",
                                            Layout.genericSymbol, Layout.genericSymbol])
        XCTAssertNotNil(UIImage(systemName: Layout.genericSymbol))
    }

    func testServerRowsAreRenderedInsteadOfTheCodeCopy() throws {
        let served = try quote(coverage: ["Checkout body", "Free returns\nFee is waived.", "Lost parcels\nWe refund or reship."])
        let shown = texts(try build(quote: served))
        for expected in ["What's covered", "Free returns", "Fee is waived.", "Lost parcels", "We refund or reship.",
                         "Instant resolution", "24/7 support", "TORRID"] {
            XCTAssertTrue(shown.contains(expected), "missing \(expected) in \(shown)")
        }
        XCTAssertFalse(shown.contains("Checkout body"))
        XCTAssertFalse(shown.contains("Defective"))
        let headerTitle = TorridCardParts.titleText(served, theme: TorridTheme.make())
        XCTAssertTrue(headerTitle.hasPrefix("Worry-Free Purchase for "), headerTitle)
        XCTAssertTrue(shown.contains(headerTitle), "missing header title \(headerTitle) in \(shown)")
    }

    func testTheFallbackRendersTodaysCopyWhenTheQuoteHasNoUsableRows() throws {
        for coverage in [nil, [], ["Only the body"], ["Body", "malformed"]] as [[String]?] {
            let shown = texts(try build(quote: try quote(coverage: coverage)))
            for expected in ["Defective", "Product damaged during shipping or delivery.", "Extended returns"] {
                XCTAssertTrue(shown.contains(expected), "missing \(expected) for \(String(describing: coverage))")
            }
        }
    }
}

import XCTest
import UIKit
@testable import SeelWidget

private final class SpyWidgetProvider: WFPWidgetLayoutProvider {
    var defaultShowDisclaimer: Bool { true }
    private(set) var buildCount = 0
    private(set) var updateCount = 0
    private(set) var lastQuoteType: String?

    func buildLayout(in container: UIView, actions: WFPWidgetLayoutActions) {
        buildCount += 1
        container.addSubview(UIView())
    }

    func updateLayout(in container: UIView, data: WFPWidgetLayoutData) {
        updateCount += 1
        lastQuoteType = data.quoteResponse?.type
    }
}

private final class SpyInfoProvider: WFPInfoLayoutProvider {
    var preferredPresentationStyle: UIModalPresentationStyle { .pageSheet }
    private(set) var buildCount = 0

    func buildLayout(in viewController: UIViewController, quoteResponse: QuotesResponse?, actions: WFPInfoLayoutActions) {
        buildCount += 1
    }
}

@MainActor
final class SeelWFPViewLayoutInjectionTests: XCTestCase {

    private func quote(type: String) throws -> QuotesResponse {
        let json = #"{"quote_id":"q_1","type":"\#(type)","price":1.5,"currency":"USD","status":"accepted"}"#
        return try JSONDecoder().decode(QuotesResponse.self, from: Data(json.utf8))
    }

    func testSpyProviderIsBuiltOnceAndPushedCurrentState() {
        let view = SeelWFPView(frame: .zero)
        let spy = SpyWidgetProvider()
        view.customLayoutProvider = spy
        XCTAssertEqual(spy.buildCount, 1)
        XCTAssertEqual(spy.updateCount, 1)
    }

    func testTypeChangeKeepsTheSpyAndRefreshesIt() throws {
        let view = SeelWFPView(frame: .zero)
        let spy = SpyWidgetProvider()
        view.customLayoutProvider = spy

        view.applyQuoteResult(.success(try quote(type: "seel-wfp")))
        view.applyQuoteResult(.success(try quote(type: "ebth-wfp")))

        XCTAssertEqual(spy.buildCount, 1)
        XCTAssertEqual(spy.lastQuoteType, "ebth-wfp")
    }

    func testNilAfterCustomRebuildsWithTheFactoryAndStopsCallingTheSpy() throws {
        let view = SeelWFPView(frame: .zero)
        let spy = SpyWidgetProvider()
        view.customLayoutProvider = spy
        view.applyQuoteResult(.success(try quote(type: "seel-wfp")))
        let marker = view.subviews.first
        let updatesBefore = spy.updateCount

        view.customLayoutProvider = nil

        XCTAssertFalse(view.subviews.contains { $0 === marker })
        XCTAssertFalse(view.subviews.isEmpty)
        view.applyQuoteResult(.success(try quote(type: "seel-wfp")))
        XCTAssertEqual(spy.updateCount, updatesBefore)
        XCTAssertEqual(spy.buildCount, 1)
    }

    func testNilWhileUnsetAndSameInstanceDoNotRebuild() {
        let view = SeelWFPView(frame: .zero)
        let before = view.subviews
        view.customLayoutProvider = nil
        view.customLayoutProvider = nil
        XCTAssertEqual(view.subviews.count, before.count)
        XCTAssertTrue(zip(view.subviews, before).allSatisfy { $0 === $1 })

        let spy = SpyWidgetProvider()
        view.customLayoutProvider = spy
        view.customLayoutProvider = spy
        XCTAssertEqual(spy.buildCount, 1)
    }

    func testInfoViewControllerUsesTheCustomInfoProvider() throws {
        let view = SeelWFPView(frame: .zero)
        let spy = SpyInfoProvider()
        view.customInfoLayoutProvider = spy
        view.applyQuoteResult(.success(try quote(type: "seel-wfp")))

        let controller = view.makeInfoViewController()
        controller.loadViewIfNeeded()

        XCTAssertEqual(spy.buildCount, 1)
        XCTAssertEqual(controller.modalPresentationStyle, .pageSheet)
    }

    func testInfoViewControllerFallsBackToTheFactoryWhenUnset() throws {
        let view = SeelWFPView(frame: .zero)
        view.applyQuoteResult(.success(try quote(type: "seel-wfp")))
        let controller = view.makeInfoViewController()
        XCTAssertEqual(controller.modalPresentationStyle, .overFullScreen)
    }
}

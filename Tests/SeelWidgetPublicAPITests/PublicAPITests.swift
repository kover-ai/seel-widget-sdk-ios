import XCTest
import UIKit
import SeelWidget

final class HostWidgetProvider: WFPWidgetLayoutProvider, WFPInfoLayoutProvider {
    var defaultShowDisclaimer: Bool { false }
    func buildLayout(in container: UIView, actions: WFPWidgetLayoutActions) {}
    func updateLayout(in container: UIView, data: WFPWidgetLayoutData) {}
    func buildLayout(in viewController: UIViewController, quoteResponse: QuotesResponse?, actions: WFPInfoLayoutActions) {}
}

@MainActor
final class PublicAPITests: XCTestCase {
    func testHostCanConformAndConstructLayoutTypes() {
        let data = WFPWidgetLayoutData(
            quoteResponse: nil, loading: false, toggleStyle: .switchStyle, toggleIsOn: true,
            normalBackgroundColor: .white, selectedBackgroundColor: .white,
            disabledBackgroundColor: .gray, showDisclaimer: true
        )
        let widgetActions = WFPWidgetLayoutActions(onInfoTapped: {}, onToggleChanged: { _ in }, onDisabledTapped: {})
        let infoActions = WFPInfoLayoutActions(onClose: {}, onOptIn: {}, onNoNeed: {}, onPrivacyPolicy: {}, onTerms: {})
        let provider = HostWidgetProvider()
        XCTAssertEqual(provider.preferredPresentationStyle, .overFullScreen)
        XCTAssertFalse(data.loading)
        _ = (widgetActions, infoActions)
    }
}

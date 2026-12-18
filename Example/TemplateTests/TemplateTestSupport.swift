import UIKit
import ExampleTemplate
@testable import SeelWidget

final class ActionSpyProvider: WFPWidgetLayoutProvider {
    var defaultShowDisclaimer: Bool { inner.defaultShowDisclaimer }
    private let inner: WFPWidgetLayoutProvider
    private(set) var infoTaps = 0
    private(set) var toggles: [Bool] = []

    init(_ inner: WFPWidgetLayoutProvider) {
        self.inner = inner
    }

    func buildLayout(in container: UIView, actions: WFPWidgetLayoutActions) {
        inner.buildLayout(in: container, actions: WFPWidgetLayoutActions(
            onInfoTapped: { [weak self] in
                self?.infoTaps += 1
                actions.onInfoTapped()
            },
            onToggleChanged: { [weak self] isOn in
                self?.toggles.append(isOn)
                actions.onToggleChanged(isOn)
            },
            onDisabledTapped: actions.onDisabledTapped))
    }

    func updateLayout(in container: UIView, data: WFPWidgetLayoutData) {
        inner.updateLayout(in: container, data: data)
    }
}

enum TemplateTestSupport {

    static func quote(status: String = "accepted", price: String = "1.98") throws -> QuotesResponse {
        let json = TorridFixtures.quoteJSON
            .replacingOccurrences(of: "\"accepted\"", with: "\"\(status)\"")
            .replacingOccurrences(of: "\"price\":1.98", with: "\"price\":\(price)")
        return try JSONDecoder().decode(QuotesResponse.self, from: Data(json.utf8))
    }

    @MainActor
    static func host(_ provider: WFPWidgetLayoutProvider) -> SeelWFPView {
        let view = SeelWFPView(frame: .zero)
        view.customLayoutProvider = provider
        return view
    }

    @MainActor
    static func layOut(_ view: UIView, width: CGFloat = 390) {
        // A frame-based host would pin its own height to 0, so the pinned content is measured instead.
        guard let content = view.subviews.first else { return }
        let fitted = content.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel)
        view.frame = CGRect(x: 0, y: 0, width: width, height: fitted.height)
        view.layoutIfNeeded()
    }

    @MainActor
    static func find<T: UIView>(_ type: T.Type, id: String, in root: UIView) -> T? {
        findAll(type, id: id, in: root).first
    }

    @MainActor
    static func findAny<T: UIView>(_ type: T.Type, in root: UIView) -> T? {
        if let match = root as? T { return match }
        for sub in root.subviews { if let found = findAny(type, in: sub) { return found } }
        return nil
    }

    @MainActor
    static func findAll<T: UIView>(_ type: T.Type, id: String, in root: UIView) -> [T] {
        var found: [T] = []
        if let match = root as? T, root.accessibilityIdentifier == id { found.append(match) }
        for sub in root.subviews { found += findAll(type, id: id, in: sub) }
        return found
    }

    @MainActor
    static func findAll<T: UIView>(_ type: T.Type, in root: UIView) -> [T] {
        var found: [T] = []
        if let match = root as? T { found.append(match) }
        for sub in root.subviews { found += findAll(type, in: sub) }
        return found
    }

    static func luminance(_ color: UIColor) -> Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        func linear(_ c: CGFloat) -> Double {
            let v = Double(c)
            return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    static func contrast(_ a: UIColor, _ b: UIColor) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }
}

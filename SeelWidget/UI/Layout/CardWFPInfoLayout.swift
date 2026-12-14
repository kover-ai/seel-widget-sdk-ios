import UIKit
import SnapKit

/// Opt-in pop-out presentation of the WFP info content (experimental public API; may change).
///
/// A card sized to its content floats over a dimmed backdrop; the close icon and a tap on the backdrop dismiss it.
/// Assign it to `SeelWFPView.customInfoLayoutProvider`. Nothing selects it by default, so the full-screen
/// `DefaultWFPInfoLayout` and the EBTH layout are unchanged.
public final class CardWFPInfoLayout: WFPInfoLayoutProvider {

    private let theme: SeelTheme

    public init(theme: SeelTheme = .default) {
        self.theme = theme
    }

    // overFullScreen keeps the presenting screen alive underneath, which the Torrid opt-in mirror relies on.
    public var preferredPresentationStyle: UIModalPresentationStyle { .overFullScreen }

    public func buildLayout(
        in viewController: UIViewController,
        quoteResponse: QuotesResponse?,
        actions: WFPInfoLayoutActions
    ) {
        let view = viewController.view!
        view.backgroundColor = UIColor.black.withAlphaComponent(0.6)

        // A sibling behind the card rather than a gesture on the root, so taps inside the card never dismiss.
        let backdrop = UIButton(type: .custom)
        backdrop.addTapHandler { actions.onClose() }
        backdrop.isAccessibilityElement = false

        let card = UIView()
        card.backgroundColor = theme.colors.cardBackground
        card.layer.cornerRadius = 8
        card.layer.borderWidth = 1
        card.layer.borderColor = theme.colors.cardBorder.cgColor
        card.clipsToBounds = true

        let header = makeHeader(quoteResponse: quoteResponse, actions: actions)

        let scrollView = UIScrollView()
        scrollView.showsHorizontalScrollIndicator = false
        let contentView = UIView()

        let seelLabel = UILabel()
        seelLabel.text = "What's Covered by Seel"
        seelLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        seelLabel.textColor = theme.colors.textPrimary
        seelLabel.numberOfLines = 0

        let coverageDetailsView = CoverageDetailsView(frame: .zero)
        coverageDetailsView.quoteResponse = quoteResponse
        coverageDetailsView.updateViews()

        let coverageTipsView = CoverageTipsView()

        let coverageInfoFooter = CoverageInfoFooter()
        coverageInfoFooter.optedInClicked = { actions.onOptIn() }
        coverageInfoFooter.noNeedClicked = { actions.onNoNeed() }
        coverageInfoFooter.privacyPolicyClicked = { actions.onPrivacyPolicy() }
        coverageInfoFooter.termsClicked = { actions.onTerms() }

        view.addSubview(backdrop)
        view.addSubview(card)
        card.addSubview(header)
        card.addSubview(scrollView)
        scrollView.addSubview(contentView)
        [seelLabel, coverageDetailsView, coverageTipsView, coverageInfoFooter].forEach(contentView.addSubview)

        backdrop.snp.makeConstraints { $0.edges.equalToSuperview() }
        card.snp.makeConstraints { make in
            make.center.equalTo(view.safeAreaLayoutGuide)
            make.left.right.equalTo(view.safeAreaLayoutGuide).inset(20).priority(.high)
            // Capped so an iPad or landscape card stays a card instead of stretching edge to edge.
            make.width.lessThanOrEqualTo(420)
            make.top.greaterThanOrEqualTo(view.safeAreaLayoutGuide).offset(20)
            make.bottom.lessThanOrEqualTo(view.safeAreaLayoutGuide).offset(-20)
        }
        header.snp.makeConstraints { make in
            make.top.left.right.equalToSuperview()
        }
        scrollView.snp.makeConstraints { make in
            make.top.equalTo(header.snp.bottom)
            make.left.right.bottom.equalToSuperview()
            // Hugging the content height lets a short card shrink-wrap, while the card's max height makes a tall one scroll.
            make.height.equalTo(contentView).priority(.high)
        }
        contentView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
            make.width.equalToSuperview()
        }
        seelLabel.snp.makeConstraints { make in
            make.top.equalToSuperview().offset(20)
            make.left.right.equalToSuperview().inset(20)
        }
        coverageDetailsView.snp.makeConstraints { make in
            make.top.equalTo(seelLabel.snp.bottom).offset(16)
            make.left.right.equalToSuperview().inset(20)
        }
        coverageTipsView.snp.makeConstraints { make in
            make.top.equalTo(coverageDetailsView.snp.bottom).offset(20)
            make.left.right.equalToSuperview().inset(30)
        }
        coverageInfoFooter.snp.makeConstraints { make in
            make.top.equalTo(coverageTipsView.snp.bottom).offset(20)
            make.left.right.equalToSuperview().inset(20)
            make.bottom.equalToSuperview().offset(-18)
        }
    }

    private func makeHeader(quoteResponse: QuotesResponse?, actions: WFPInfoLayoutActions) -> UIView {
        let header = UIView()
        header.backgroundColor = theme.colors.cardHeaderBackground

        let icon = UIImageView(image: UIImage(swName: "seel_icon"))
        // Decorative: the title beside it already names the product.
        icon.isAccessibilityElement = false

        let title = UILabel()
        title.font = .systemFont(ofSize: 16, weight: .bold)
        title.textColor = theme.colors.textPrimary
        title.numberOfLines = 0
        title.accessibilityTraits = .header
        var text = quoteResponse?.extraInfo?.widgetTitle ?? ""
        if let price = quoteResponse?.price {
            text += " for \(formatMoney(price, currency: quoteResponse?.currency))"
        }
        title.text = text

        let close = UIButton(type: .custom)
        close.setImage(Self.closeGlyph(color: theme.colors.textPrimary), for: .normal)
        close.accessibilityLabel = "Close"
        close.addTapHandler { actions.onClose() }

        header.addSubview(icon)
        header.addSubview(title)
        header.addSubview(close)
        icon.snp.makeConstraints { make in
            make.left.equalToSuperview().offset(20)
            make.centerY.equalToSuperview()
            make.width.height.equalTo(40)
        }
        close.snp.makeConstraints { make in
            make.right.equalToSuperview().offset(-4)
            make.centerY.equalToSuperview()
            // 44pt is the minimum touch target.
            make.width.height.equalTo(44)
        }
        title.snp.makeConstraints { make in
            make.left.equalTo(icon.snp.right).offset(10)
            make.right.equalTo(close.snp.left).offset(-4)
            make.top.greaterThanOrEqualToSuperview().offset(12)
            make.bottom.lessThanOrEqualToSuperview().offset(-12)
            make.centerY.equalToSuperview()
        }
        header.snp.makeConstraints { $0.height.greaterThanOrEqualTo(64) }
        return header
    }

    private static func closeGlyph(color: UIColor) -> UIImage {
        let size = CGSize(width: 16, height: 16)
        return UIGraphicsImageRenderer(size: size).image { _ in
            let path = UIBezierPath()
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.move(to: CGPoint(x: size.width, y: 0))
            path.addLine(to: CGPoint(x: 0, y: size.height))
            path.lineWidth = 2
            color.setStroke()
            path.stroke()
        }
    }
}

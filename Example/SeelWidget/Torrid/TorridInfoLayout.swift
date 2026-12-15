import UIKit
import SeelWidget

// Set on the Torrid cards only, so the SDK's default full-screen info screen stays as it is for every other brand.
// The "What's covered" rows come from the quote's coverage_details_text, with the rows below as the fallback.
// The header title comes from the quote too. The two tiles, the TORRID wordmark text, the tagline and every icon stay
// in code, so Torrid edits those here.
public final class TorridInfoLayout: WFPInfoLayoutProvider {

    private let theme: SeelTheme

    public init(theme: SeelTheme = TorridTheme.make()) {
        self.theme = theme
    }

    // overFullScreen keeps the presenting screen alive underneath and visible through the dimmed backdrop.
    public var preferredPresentationStyle: UIModalPresentationStyle { .overFullScreen }

    struct CoveredRow: Equatable {
        let symbol: String
        let title: String
        let text: String
    }

    private static let covered: [CoveredRow] = [
        CoveredRow(symbol: "shippingbox", title: "Defective", text: "Product damaged during shipping or delivery."),
        CoveredRow(symbol: "mappin.and.ellipse", title: "Not delivered", text: "The package was lost or never arrived."),
        CoveredRow(symbol: "clock", title: "Significantly delayed",
                   text: "Shipment is significantly delayed beyond the promised delivery date."),
        CoveredRow(symbol: "box.truck", title: "Free return shipping", text: "Get your return shipping cost covered."),
        CoveredRow(symbol: "calendar", title: "Extended returns",
                   text: "Enjoy an extra 30 days to return your items. Returns after the standard 60-day return window must be shipped back and cannot be returned in-store."),
    ]

    // Exists from iOS 13, the package minimum, so a server list longer than the symbol list never gets a missing icon.
    static let genericSymbol = "checkmark.circle"

    // Entry 0 is the checkout card body, so rows start at index 1 and are never shown twice.
    static func coveredRows(from entries: [String]?) -> [CoveredRow] {
        let parsed = (entries ?? []).dropFirst().compactMap { (entry: String) -> (title: String, text: String)? in
            guard let split = entry.firstIndex(where: { $0.isNewline }) else { return nil }
            let title = entry[..<split].trimmingCharacters(in: .whitespacesAndNewlines)
            let text = entry[entry.index(after: split)...].trimmingCharacters(in: .whitespacesAndNewlines)
            if title.isEmpty || text.isEmpty { return nil }
            return (title: title, text: text)
        }
        guard !parsed.isEmpty else { return covered }
        return parsed.enumerated().map { index, row in
            CoveredRow(symbol: index < covered.count ? covered[index].symbol : genericSymbol, title: row.title, text: row.text)
        }
    }

    private static let tiles: [(symbol: String, title: String, text: String)] = [
        ("bolt", "Instant resolution", "Quick resolution in just a few clicks."),
        ("headphones", "24/7 support", "Get help anytime with fast response."),
    ]

    public func buildLayout(
        in viewController: UIViewController,
        quoteResponse: QuotesResponse?,
        actions: WFPInfoLayoutActions
    ) {
        let view = viewController.view!
        view.backgroundColor = UIColor.black.withAlphaComponent(0.6)

        // A sibling behind the card rather than a gesture on the root, so taps inside the card never dismiss.
        let backdrop = UIButton(type: .custom)
        backdrop.isAccessibilityElement = false
        backdrop.addClosure(actions.onClose)

        let card = UIView()
        card.backgroundColor = theme.colors.cardBackground
        card.layer.cornerRadius = 8
        card.layer.borderWidth = 1
        card.layer.borderColor = theme.colors.cardBorder.cgColor
        card.clipsToBounds = true

        let header = makeHeader(quoteResponse: quoteResponse, actions: actions)
        let footer = makeFooter(actions: actions)
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        let content = makeContent(rows: Self.coveredRows(from: quoteResponse?.extraInfo?.coverageDetailsText))

        [backdrop, card].forEach { view.addSubview($0) }
        [header, scroll, footer].forEach { card.addSubview($0) }
        scroll.addSubview(content)
        [backdrop, card, header, scroll, footer, content].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

        let safe = view.safeAreaLayoutGuide
        // Hugging the content height lets a short card shrink-wrap, while the required top and bottom bounds make a
        // tall one scroll.
        let hug = scroll.heightAnchor.constraint(equalTo: scroll.contentLayoutGuide.heightAnchor)
        // Below the 750 that labels resist vertical compression at, so a tall card scrolls instead of squashing text.
        hug.priority = UILayoutPriority(740)
        // Preferred width 420 yields to the required side margins on a phone, and content compresses instead of
        // pushing the card wider than the screen; on an iPad or in landscape the card stays at 420.
        let preferredWidth = card.widthAnchor.constraint(equalToConstant: 420)
        // Above the 750 labels resist compression at, so text wraps instead of widening the card.
        preferredWidth.priority = UILayoutPriority(800)
        let sides = [
            preferredWidth,
            card.leadingAnchor.constraint(greaterThanOrEqualTo: safe.leadingAnchor, constant: 20),
            card.trailingAnchor.constraint(lessThanOrEqualTo: safe.trailingAnchor, constant: -20),
        ]

        NSLayoutConstraint.activate(sides + [
            hug,
            backdrop.topAnchor.constraint(equalTo: view.topAnchor),
            backdrop.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            backdrop.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backdrop.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            card.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: safe.centerYAnchor),
            card.topAnchor.constraint(greaterThanOrEqualTo: safe.topAnchor, constant: 20),
            card.bottomAnchor.constraint(lessThanOrEqualTo: safe.bottomAnchor, constant: -20),
            header.topAnchor.constraint(equalTo: card.topAnchor),
            header.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: header.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: footer.topAnchor),
            footer.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            footer.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            footer.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
        ])
    }

    private func label(_ text: String, size: CGFloat, weight: UIFont.Weight, color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = color
        label.numberOfLines = 0
        return label
    }

    private func icon(_ symbol: String, size: CGFloat) -> UIImageView {
        let image = UIImage(systemName: symbol) ?? UIImage(systemName: "shippingbox") ?? UIImage(systemName: "cart") ?? UIImage(systemName: "circle")
        let view = UIImageView(image: image)
        view.tintColor = theme.colors.accent
        view.contentMode = .scaleAspectFit
        // The row title carries the meaning; the icon is decoration.
        view.isAccessibilityElement = false
        view.setContentHuggingPriority(.required, for: .horizontal)
        view.widthAnchor.constraint(equalToConstant: size).isActive = true
        view.heightAnchor.constraint(equalToConstant: size).isActive = true
        return view
    }

    private func makeHeader(quoteResponse: QuotesResponse?, actions: WFPInfoLayoutActions) -> UIView {
        let header = UIView()
        header.backgroundColor = theme.colors.cardHeaderBackground

        let wordmark = UILabel()
        wordmark.attributedText = NSAttributedString(string: "TORRID", attributes: [
            .font: UIFont.systemFont(ofSize: 22, weight: .bold),
            .foregroundColor: theme.colors.textPrimary,
            .kern: 5,
        ])

        let close = UIButton(type: .custom)
        close.setImage(Self.closeGlyph(color: theme.colors.textPrimary), for: .normal)
        close.accessibilityLabel = "Close"
        close.addClosure(actions.onClose)

        let mark = icon("checkmark.shield", size: 26)
        let title = label(
            quoteResponse.map { TorridCardParts.titleText($0, theme: theme) } ?? "Worry-Free Purchase®",
            size: 18, weight: .bold, color: theme.colors.textPrimary)
        title.numberOfLines = 0
        title.accessibilityTraits = .header
        let titleRow = UIStackView(arrangedSubviews: [mark, title])
        titleRow.spacing = 8
        titleRow.alignment = .center

        let tagline = label("We've got you covered for complete peace of mind.", size: 13, weight: .regular, color: theme.colors.textPrimary)
        tagline.textAlignment = .center

        let centered = UIStackView(arrangedSubviews: [titleRow, tagline])
        centered.axis = .vertical
        centered.alignment = .center
        centered.spacing = 4

        [wordmark, close, centered].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            header.addSubview($0)
        }
        NSLayoutConstraint.activate([
            wordmark.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 20),
            wordmark.centerYAnchor.constraint(equalTo: close.centerYAnchor),
            close.topAnchor.constraint(equalTo: header.topAnchor, constant: 4),
            close.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -4),
            // 44pt is the minimum touch target.
            close.widthAnchor.constraint(equalToConstant: 44),
            close.heightAnchor.constraint(equalToConstant: 44),
            centered.topAnchor.constraint(equalTo: close.bottomAnchor, constant: 0),
            centered.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 16),
            centered.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -16),
            centered.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -16),
        ])
        return header
    }

    private func makeContent(rows covered: [CoveredRow]) -> UIView {
        let heading = label("What's covered", size: 18, weight: .bold, color: theme.colors.textPrimary)
        heading.accessibilityTraits = .header

        var rows: [UIView] = [heading]
        for item in covered {
            let text = textBlock(item.title, item.text, titleSize: 16)
            let row = UIStackView(arrangedSubviews: [icon(item.symbol, size: 24), text])
            row.spacing = 14
            row.alignment = .top
            rows.append(row)
        }
        let tileViews = Self.tiles.map(tile)
        let tileRow = UIStackView(arrangedSubviews: tileViews)
        tileRow.spacing = 12
        tileRow.distribution = .fillEqually
        rows.append(tileRow)

        let stack = UIStackView(arrangedSubviews: rows)
        stack.axis = .vertical
        stack.spacing = 18
        stack.setCustomSpacing(22, after: rows[rows.count - 2])
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        return stack
    }

    private func textBlock(_ title: String, _ text: String, titleSize: CGFloat) -> UIView {
        let stack = UIStackView(arrangedSubviews: [
            label(title, size: titleSize, weight: .bold, color: theme.colors.textPrimary),
            label(text, size: 14, weight: .regular, color: theme.colors.textSecondary),
        ])
        stack.axis = .vertical
        stack.spacing = 2
        return stack
    }

    private func tile(_ item: (symbol: String, title: String, text: String)) -> UIView {
        let stack = UIStackView(arrangedSubviews: [icon(item.symbol, size: 22), textBlock(item.title, item.text, titleSize: 15)])
        stack.axis = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 14, left: 14, bottom: 14, right: 14)
        // A UIStackView draws no layer border or fill before iOS 14, so the outline lives on a plain container.
        let box = UIView()
        box.layer.borderWidth = 1
        box.layer.borderColor = theme.colors.cardBorder.cgColor
        box.layer.cornerRadius = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: box.topAnchor),
            stack.bottomAnchor.constraint(equalTo: box.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor),
        ])
        return box
    }

    private func makeFooter(actions: WFPInfoLayoutActions) -> UIView {
        func link(_ text: String, _ action: @escaping () -> Void) -> UIButton {
            let button = UIButton(type: .custom)
            button.setAttributedTitle(
                TorridCardParts.underlined(text, font: .systemFont(ofSize: 13), color: theme.colors.link), for: .normal)
            button.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            button.titleLabel?.adjustsFontSizeToFitWidth = true
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
            button.addClosure(action)
            return button
        }
        // Attribution gives way first on a narrow phone so a legal link is never clipped.
        let poweredBy = TorridCardParts.poweredByLabel(theme: theme, size: 11)
        // Below the links' 250, so the attribution is the one that gives way.
        poweredBy.setContentCompressionResistancePriority(UILayoutPriority(249), for: .horizontal)
        poweredBy.adjustsFontSizeToFitWidth = true
        poweredBy.minimumScaleFactor = 0.8
        let spacer = UIView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        spacer.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let row = UIStackView(arrangedSubviews: [
            link("Privacy Policy", actions.onPrivacyPolicy),
            link("Terms of Service", actions.onTerms),
            spacer,
            poweredBy,
        ])
        row.spacing = 12
        row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 4, left: 16, bottom: 4, right: 16)

        let divider = UIView()
        divider.backgroundColor = theme.colors.cardBorder
        divider.heightAnchor.constraint(equalToConstant: 1).isActive = true
        let footer = UIStackView(arrangedSubviews: [divider, row])
        footer.axis = .vertical
        return footer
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

private final class ClosureTarget: NSObject {
    private let handler: () -> Void
    init(_ handler: @escaping () -> Void) { self.handler = handler }
    @objc func invoke() { handler() }
}

nonisolated(unsafe) private var closureTargetKey: UInt8 = 0

private extension UIButton {
    // The SDK's own tap helper is internal, and UIAction needs iOS 14 while the package supports 13.
    func addClosure(_ handler: @escaping () -> Void) {
        let target = ClosureTarget(handler)
        addTarget(target, action: #selector(ClosureTarget.invoke), for: .touchUpInside)
        objc_setAssociatedObject(self, &closureTargetKey, target, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
}

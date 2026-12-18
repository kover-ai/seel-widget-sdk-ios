import UIKit
import SeelWidget

public final class TorridCartCardLayout: NSObject, WFPWidgetLayoutProvider {

    public var defaultShowDisclaimer: Bool { true }

    private let theme: SeelTheme
    private var onInfoTapped: (() -> Void)?

    private let titleLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let disclaimerLabel = UILabel()
    private let rowsStack = UIStackView()
    private let footer = UIStackView()

    private static let rowIcons = ["shippingbox", "cart", "truck.box"]

    public init(theme: SeelTheme = TorridTheme.make()) {
        self.theme = theme
        super.init()
    }

    public func buildLayout(in container: UIView, actions: WFPWidgetLayoutActions) {
        onInfoTapped = actions.onInfoTapped
        container.backgroundColor = theme.colors.cardBackground
        container.layer.borderWidth = 1
        container.layer.borderColor = theme.colors.cardBorder.cgColor
        container.layer.cornerRadius = theme.cardCornerRadius
        container.clipsToBounds = true

        let titleRow = UIStackView(arrangedSubviews: [badgeView(), titleLabel, spinner])
        titleRow.axis = .horizontal
        titleRow.spacing = 6
        titleRow.alignment = .center
        titleLabel.font = theme.fonts.title
        titleLabel.textColor = theme.colors.textPrimary
        titleLabel.numberOfLines = 0
        titleLabel.accessibilityIdentifier = "torrid.cart.title"
        spinner.hidesWhenStopped = true
        spinner.accessibilityIdentifier = "torrid.cart.spinner"

        disclaimerLabel.font = theme.fonts.caption
        disclaimerLabel.textColor = theme.colors.textPrimary
        disclaimerLabel.textAlignment = .center
        disclaimerLabel.numberOfLines = 0
        disclaimerLabel.accessibilityIdentifier = "torrid.cart.disclaimer"

        let headerStack = UIStackView(arrangedSubviews: [titleRow, disclaimerLabel])
        headerStack.axis = .vertical
        headerStack.alignment = .center
        headerStack.spacing = 4
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        // UIStackView draws no background before iOS 14, so the band lives on a wrapper view.
        let header = UIView()
        header.backgroundColor = theme.colors.cardHeaderBackground
        header.addSubview(headerStack)
        NSLayoutConstraint.activate([
            headerStack.topAnchor.constraint(equalTo: header.topAnchor, constant: 10),
            headerStack.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -10),
            headerStack.leadingAnchor.constraint(greaterThanOrEqualTo: header.leadingAnchor, constant: 12),
            headerStack.trailingAnchor.constraint(lessThanOrEqualTo: header.trailingAnchor, constant: -12),
            headerStack.centerXAnchor.constraint(equalTo: header.centerXAnchor),
        ])

        rowsStack.axis = .vertical
        rowsStack.spacing = 12
        rowsStack.isLayoutMarginsRelativeArrangement = true
        rowsStack.layoutMargins = UIEdgeInsets(top: 12, left: 12, bottom: 8, right: 12)

        let learnMore = UIButton(type: .system)
        learnMore.setAttributedTitle(
            TorridCardParts.underlined(TorridCardParts.learnMoreText, font: theme.fonts.caption, color: theme.colors.link),
            for: .normal)
        learnMore.contentHorizontalAlignment = .leading
        learnMore.accessibilityIdentifier = "torrid.cart.learnMore"
        learnMore.addTarget(self, action: #selector(learnMoreTapped), for: .touchUpInside)
        learnMore.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true

        let powered = TorridCardParts.poweredByLabel(theme: theme)
        footer.axis = .horizontal
        footer.alignment = .center
        footer.addArrangedSubview(learnMore)
        powered.setContentHuggingPriority(.required, for: .horizontal)
        learnMore.setContentHuggingPriority(.defaultLow, for: .horizontal)
        footer.addArrangedSubview(powered)
        footer.isLayoutMarginsRelativeArrangement = true
        footer.layoutMargins = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        let divider = UIView()
        divider.backgroundColor = theme.colors.cardBorder
        divider.heightAnchor.constraint(equalToConstant: 1).isActive = true

        let root = UIStackView(arrangedSubviews: [header, rowsStack, divider, footer])
        root.axis = .vertical
        root.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: container.topAnchor),
            root.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            root.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
    }

    public func updateLayout(in container: UIView, data: WFPWidgetLayoutData) {
        container.isHidden = !TorridCardParts.shouldShow(data)
        if data.loading { spinner.startAnimating() } else { spinner.stopAnimating() }
        guard let quote = data.quoteResponse else {
            titleLabel.text = theme.checkoutPlusCopy.defaultProductName
            disclaimerLabel.text = nil
            disclaimerLabel.isHidden = true
            rowsStack.isHidden = true
            footer.isHidden = true
            return
        }
        titleLabel.text = TorridCardParts.titleText(quote, theme: theme)
        disclaimerLabel.text = quote.extraInfo?.widgetDisclaimer
        disclaimerLabel.isHidden = !data.showDisclaimer || (disclaimerLabel.text ?? "").isEmpty
        rowsStack.isHidden = false
        footer.isHidden = false

        rowsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (index, entry) in (quote.extraInfo?.displayWidgetText ?? []).enumerated() {
            rowsStack.addArrangedSubview(row(entry, iconName: Self.rowIcons[index % Self.rowIcons.count]))
        }
    }

    @objc private func learnMoreTapped() {
        onInfoTapped?()
    }

    private func row(_ entry: String, iconName: String) -> UIView {
        let parts = entry.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
        let text = UIStackView()
        text.axis = .vertical
        text.spacing = 2
        text.addArrangedSubview(label(String(parts[0]), font: theme.fonts.body, color: theme.colors.textPrimary, id: "torrid.cart.rowTitle"))
        if parts.count > 1 {
            text.addArrangedSubview(label(String(parts[1]), font: theme.fonts.caption, color: theme.colors.textSecondary, id: "torrid.cart.rowCaption"))
        }
        let icon = iconView(iconName)
        let row = UIStackView(arrangedSubviews: [icon, text])
        row.axis = .horizontal
        row.alignment = .top
        row.spacing = 10
        return row
    }

    private func label(_ text: String, font: UIFont, color: UIColor, id: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = font
        label.textColor = color
        label.numberOfLines = 0
        label.accessibilityIdentifier = id
        return label
    }

    private func badgeView() -> UIView {
        let badge = UIView()
        badge.backgroundColor = theme.colors.accent
        badge.layer.cornerRadius = 4
        badge.accessibilityIdentifier = "torrid.cart.badge"
        badge.setContentHuggingPriority(.required, for: .horizontal)
        badge.widthAnchor.constraint(equalToConstant: 20).isActive = true
        badge.heightAnchor.constraint(equalToConstant: 20).isActive = true
        let glyph = UIImageView(image: UIImage(systemName: "shippingbox") ?? UIImage(systemName: "cart"))
        glyph.tintColor = .white
        glyph.contentMode = .scaleAspectFit
        glyph.translatesAutoresizingMaskIntoConstraints = false
        badge.addSubview(glyph)
        NSLayoutConstraint.activate([
            glyph.centerXAnchor.constraint(equalTo: badge.centerXAnchor),
            glyph.centerYAnchor.constraint(equalTo: badge.centerYAnchor),
            glyph.widthAnchor.constraint(equalToConstant: 14),
            glyph.heightAnchor.constraint(equalToConstant: 14),
        ])
        return badge
    }

    private func iconView(_ name: String) -> UIImageView {
        let image = UIImage(systemName: name) ?? UIImage(systemName: "shippingbox") ?? UIImage(systemName: "cart")
        let view = UIImageView(image: image)
        view.tintColor = theme.colors.accent
        view.contentMode = .scaleAspectFit
        view.setContentHuggingPriority(.required, for: .horizontal)
        view.widthAnchor.constraint(equalToConstant: 20).isActive = true
        view.heightAnchor.constraint(equalToConstant: 20).isActive = true
        return view
    }
}

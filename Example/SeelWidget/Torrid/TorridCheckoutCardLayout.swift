import UIKit
import SeelWidget

public final class TorridCheckoutCardLayout: NSObject, WFPWidgetLayoutProvider {

    public enum Mode {
        case checkbox
        case readOnly
    }

    public var defaultShowDisclaimer: Bool { false }

    private let theme: SeelTheme
    private let mode: Mode
    private var actions: WFPWidgetLayoutActions?
    private var isChecked = false

    private let checkbox = UIButton(type: .custom)
    private let titleLabel = UILabel()
    private let bodyLabel = UILabel()

    public init(mode: Mode, theme: SeelTheme = TorridTheme.make()) {
        self.mode = mode
        self.theme = theme
        super.init()
    }

    public func buildLayout(in container: UIView, actions: WFPWidgetLayoutActions) {
        self.actions = actions
        container.backgroundColor = theme.colors.cardHeaderBackground
        container.layer.borderWidth = 1
        container.layer.borderColor = theme.colors.cardBorder.cgColor
        container.layer.cornerRadius = theme.cardCornerRadius

        titleLabel.font = theme.fonts.title
        titleLabel.textColor = theme.colors.textPrimary
        titleLabel.numberOfLines = 0
        titleLabel.accessibilityIdentifier = "torrid.checkout.title"

        bodyLabel.numberOfLines = 0
        bodyLabel.isUserInteractionEnabled = true
        bodyLabel.accessibilityIdentifier = "torrid.checkout.body"
        bodyLabel.accessibilityTraits = .link
        bodyLabel.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: TorridCardParts.learnMoreText, target: self, selector: #selector(learnMoreAccessibilityAction))
        ]
        bodyLabel.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(learnMoreTapped)))

        let powered = TorridCardParts.poweredByLabel(theme: theme)
        let poweredRow = UIStackView(arrangedSubviews: [UIView(), powered])

        let text = UIStackView(arrangedSubviews: [titleLabel, bodyLabel, poweredRow])
        text.axis = .vertical
        text.spacing = 4
        text.setCustomSpacing(8, after: bodyLabel)

        let root = UIStackView()
        root.axis = .horizontal
        root.alignment = .top
        root.spacing = 4
        root.isLayoutMarginsRelativeArrangement = true
        root.layoutMargins = UIEdgeInsets(top: 8, left: mode == .checkbox ? 4 : 14, bottom: 10, right: 14)
        root.translatesAutoresizingMaskIntoConstraints = false
        if mode == .checkbox {
            configureCheckbox()
            root.addArrangedSubview(checkbox)
        }
        root.addArrangedSubview(text)
        container.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: container.topAnchor),
            root.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            root.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
    }

    public func updateLayout(in container: UIView, data: WFPWidgetLayoutData) {
        setChecked(data.toggleIsOn)
        container.isHidden = !TorridCardParts.shouldShow(data)
        guard let quote = data.quoteResponse else {
            titleLabel.text = theme.checkoutPlusCopy.defaultProductName
            bodyLabel.attributedText = nil
            return
        }
        titleLabel.text = TorridCardParts.titleText(quote, theme: theme)
        checkbox.accessibilityLabel = titleLabel.text
        let body = quote.extraInfo?.coverageDetailsText?.first ?? ""
        let text = NSMutableAttributedString(
            string: body.isEmpty ? "" : body + " ",
            attributes: [.font: theme.fonts.caption, .foregroundColor: theme.colors.textSecondary])
        text.append(TorridCardParts.underlined(TorridCardParts.learnMoreText, font: theme.fonts.caption, color: theme.colors.link))
        bodyLabel.attributedText = text
    }

    @objc private func learnMoreTapped() {
        actions?.onInfoTapped()
    }

    @objc private func learnMoreAccessibilityAction() -> Bool {
        actions?.onInfoTapped()
        return true
    }

    @objc private func checkboxTapped() {
        setChecked(!isChecked)
        actions?.onToggleChanged(isChecked)
    }

    private func setChecked(_ checked: Bool) {
        isChecked = checked
        checkbox.isSelected = checked
        checkbox.accessibilityValue = checked ? "checked" : "unchecked"
    }

    private func configureCheckbox() {
        let tint = theme.colors.textPrimary
        checkbox.setImage(UIImage(systemName: "square"), for: .normal)
        checkbox.setImage(UIImage(systemName: "checkmark.square.fill"), for: .selected)
        checkbox.tintColor = tint
        checkbox.accessibilityIdentifier = "torrid.checkout.checkbox"
        // iOS 13 has no checkbox trait, so the state is carried by the value.
        checkbox.accessibilityTraits = .button
        checkbox.accessibilityValue = "unchecked"
        checkbox.addTarget(self, action: #selector(checkboxTapped), for: .touchUpInside)
        checkbox.setContentHuggingPriority(.required, for: .horizontal)
        checkbox.widthAnchor.constraint(equalToConstant: 44).isActive = true
        checkbox.heightAnchor.constraint(equalToConstant: 44).isActive = true
    }
}

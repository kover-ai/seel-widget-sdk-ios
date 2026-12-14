import UIKit
import SeelWidget

public final class TorridCheckoutCardLayout: NSObject, WFPWidgetLayoutProvider {

    public enum Mode {
        case checkbox
        case readOnly
    }

    public var defaultShowDisclaimer: Bool { false }

    private static let inset: CGFloat = 12
    private static let boxToTextGap: CGFloat = 10
    private static let touchPad: CGFloat = 12
    // Keeps "Learn more" as one unit at the end of the description instead of splitting across two lines.
    private static let learnMoreInline = TorridCardParts.learnMoreText.replacingOccurrences(of: " ", with: "\u{00A0}")

    private let theme: SeelTheme
    private let mode: Mode
    private var actions: WFPWidgetLayoutActions?
    private var isChecked = false

    private let checkbox = UIButton(type: .custom)
    private let checkboxIndicator = UIView()
    private let checkmark = UIImageView(image: UIImage(systemName: "checkmark"))
    private let titleLabel = UILabel()
    private let bodyLabel = TopAlignedLabel()

    public init(mode: Mode, theme: SeelTheme = TorridTheme.make()) {
        self.mode = mode
        self.theme = theme
        super.init()
    }

    public func buildLayout(in container: UIView, actions: WFPWidgetLayoutActions) {
        self.actions = actions
        container.backgroundColor = TorridTheme.checkoutCardBackground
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
        bodyLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true

        let powered = TorridCardParts.poweredByLabel(theme: theme, size: 9)
        let poweredRow = UIStackView(arrangedSubviews: [UIView(), powered])

        let text = UIStackView(arrangedSubviews: [titleLabel, bodyLabel, poweredRow])
        text.axis = .vertical
        text.spacing = 4
        text.setCustomSpacing(2, after: bodyLabel)
        // The inset lives on the text column so the checkbox can sit on the card inset, top-aligned with the title.
        text.isLayoutMarginsRelativeArrangement = true
        text.layoutMargins = UIEdgeInsets(top: TorridCheckoutCardLayout.inset, left: 0, bottom: 6, right: TorridCheckoutCardLayout.inset)

        let root = UIStackView()
        root.axis = .horizontal
        root.alignment = .top
        // The 44pt checkbox has the 20pt box centred, so a negative gap leaves 10pt between box and text.
        root.spacing = mode == .checkbox ? TorridCheckoutCardLayout.boxToTextGap - TorridCheckoutCardLayout.touchPad : 0
        root.isLayoutMarginsRelativeArrangement = true
        root.layoutMargins = UIEdgeInsets(top: 0, left: mode == .checkbox ? 0 : TorridCheckoutCardLayout.inset, bottom: 0, right: 0)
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
        // A tap the SDK cannot honour comes back as a forced false, so the checkbox only takes taps it can honour.
        checkbox.isEnabled = !data.loading && data.quoteResponse.map(TorridBagState.isUsable) == true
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
        text.append(TorridCardParts.underlined(TorridCheckoutCardLayout.learnMoreInline, font: theme.fonts.caption, color: theme.colors.link))
        bodyLabel.attributedText = text
    }

    @objc private func learnMoreTapped() {
        actions?.onInfoTapped()
    }

    func showInfo() {
        actions?.onInfoTapped()
    }

    @objc private func learnMoreAccessibilityAction() -> Bool {
        actions?.onInfoTapped()
        return true
    }

    @objc private func checkboxTapped() {
        guard checkbox.isEnabled else { return }
        setChecked(!isChecked)
        actions?.onToggleChanged(isChecked)
    }

    private func setChecked(_ checked: Bool) {
        isChecked = checked
        checkbox.isSelected = checked
        renderCheckboxIndicator()
        checkbox.accessibilityValue = checked ? "checked" : "unchecked"
    }

    private func configureCheckboxIndicator() {
        checkboxIndicator.isUserInteractionEnabled = false
        checkboxIndicator.layer.cornerRadius = 4
        checkboxIndicator.layer.borderWidth = 1.5
        checkboxIndicator.accessibilityIdentifier = "torrid.checkout.checkbox.indicator"
        checkboxIndicator.translatesAutoresizingMaskIntoConstraints = false
        checkmark.tintColor = .white
        checkmark.contentMode = .scaleAspectFit
        checkmark.translatesAutoresizingMaskIntoConstraints = false
        checkboxIndicator.addSubview(checkmark)
        checkbox.addSubview(checkboxIndicator)
        NSLayoutConstraint.activate([
            checkboxIndicator.centerXAnchor.constraint(equalTo: checkbox.centerXAnchor),
            checkboxIndicator.centerYAnchor.constraint(equalTo: checkbox.centerYAnchor),
            checkboxIndicator.widthAnchor.constraint(equalToConstant: 20),
            checkboxIndicator.heightAnchor.constraint(equalToConstant: 20),
            checkmark.centerXAnchor.constraint(equalTo: checkboxIndicator.centerXAnchor),
            checkmark.centerYAnchor.constraint(equalTo: checkboxIndicator.centerYAnchor),
            checkmark.widthAnchor.constraint(equalToConstant: 12),
            checkmark.heightAnchor.constraint(equalToConstant: 12),
        ])
        renderCheckboxIndicator()
    }

    // CGColor values do not follow trait changes, so they are re-applied on every state change.
    private func renderCheckboxIndicator() {
        checkboxIndicator.backgroundColor = isChecked ? theme.colors.accent : .white
        checkboxIndicator.layer.borderColor = (isChecked ? theme.colors.accent : TorridTheme.checkboxBorder).cgColor
        checkmark.isHidden = !isChecked
    }

    private func configureCheckbox() {
        configureCheckboxIndicator()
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

// The body label is the Learn more tap target and may be taller than one line of copy; UILabel would centre it.
private final class TopAlignedLabel: UILabel {
    override func drawText(in rect: CGRect) {
        let fitted = textRect(forBounds: rect, limitedToNumberOfLines: numberOfLines)
        super.drawText(in: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: fitted.height))
    }
}

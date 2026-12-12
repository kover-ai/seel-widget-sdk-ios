import UIKit
import SnapKit

/// Experimental: two stacked checkout buttons (Checkout+ above plain Checkout); the host owns opt-in and navigation.
public final class SeelCheckoutPlusView: UIView {

    public var theme: SeelTheme {
        didSet { render() }
    }

    public var state: SeelCheckoutPlusState {
        didSet { render() }
    }

    public var onCheckoutPlus: (() -> Void)?
    public var onCheckout: (() -> Void)?

    private static let minButtonHeight: CGFloat = 44

    let primaryButton = UIButton(type: .custom)
    let secondaryButton = UIButton(type: .custom)
    let spinner = UIActivityIndicatorView(style: .medium)
    private let primaryTitleLabel = UILabel()
    private let primarySubtitleLabel = UILabel()
    private let secondaryTitleLabel = UILabel()
    private var resolved: SeelCheckoutPlusLabels.Resolved

    public convenience init(theme: SeelTheme) {
        self.init(frame: .zero)
        self.theme = theme
    }

    public override init(frame: CGRect) {
        theme = .default
        state = SeelCheckoutPlusState(subtotal: 0, currency: "USD")
        resolved = SeelCheckoutPlusLabels.resolve(state: state, copy: theme.checkoutPlusCopy)
        super.init(frame: frame)
        setup()
        render()
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // CGColor borders do not follow trait changes, so a dynamic theme colour would go stale.
    public override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            render()
        }
    }

    private func setup() {
        let stack = UIStackView(arrangedSubviews: [primaryButton, secondaryButton])
        stack.axis = .vertical
        stack.spacing = 8
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }

        [primaryTitleLabel, primarySubtitleLabel, secondaryTitleLabel].forEach {
            $0.textAlignment = .center
            $0.numberOfLines = 0
        }
        primarySubtitleLabel.isHidden = true
        spinner.hidesWhenStopped = true

        let titleRow = UIStackView(arrangedSubviews: [spinner, primaryTitleLabel])
        titleRow.axis = .horizontal
        titleRow.spacing = 8
        titleRow.alignment = .center
        let primaryContent = UIStackView(arrangedSubviews: [titleRow, primarySubtitleLabel])
        primaryContent.axis = .vertical
        primaryContent.alignment = .center
        primaryContent.spacing = 2
        embed(primaryContent, in: primaryButton)
        embed(secondaryTitleLabel, in: secondaryButton)

        secondaryButton.layer.borderWidth = 1
        primaryButton.addTarget(self, action: #selector(primaryTapped), for: .touchUpInside)
        secondaryButton.addTarget(self, action: #selector(secondaryTapped), for: .touchUpInside)
    }

    private func embed(_ content: UIView, in button: UIButton) {
        // Labels sit inside the button as passive subviews so the button's own touch handling is untouched.
        content.isUserInteractionEnabled = false
        button.addSubview(content)
        // UIStackView pins a hidden button to zero height at required priority, so the vertical rules give way at 999.
        content.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(16)
            $0.top.bottom.equalToSuperview().inset(12).priority(999)
        }
        button.snp.makeConstraints { $0.height.greaterThanOrEqualTo(Self.minButtonHeight).priority(999) }
    }

    private func render() {
        let colors = theme.colors
        let fonts = theme.fonts
        resolved = SeelCheckoutPlusLabels.resolve(state: state, copy: theme.checkoutPlusCopy)

        primaryButton.isHidden = !resolved.primaryVisible
        primaryButton.isEnabled = resolved.primaryEnabled
        primaryButton.backgroundColor = resolved.primaryEnabled ? colors.primaryButtonBackground : colors.disabledButtonBackground
        primaryButton.layer.cornerRadius = theme.buttonCornerRadius
        let primaryText = resolved.primaryEnabled ? colors.primaryButtonText : colors.disabledButtonText
        primaryTitleLabel.text = resolved.primaryTitle
        primaryTitleLabel.font = fonts.buttonTitle
        primaryTitleLabel.textColor = primaryText
        let subtitle = resolved.primarySubtitle ?? ""
        primarySubtitleLabel.text = subtitle
        primarySubtitleLabel.font = fonts.buttonSubtitle
        primarySubtitleLabel.textColor = primaryText
        primarySubtitleLabel.isHidden = subtitle.isEmpty
        spinner.color = primaryText
        if resolved.primaryLoading { spinner.startAnimating() } else { spinner.stopAnimating() }

        secondaryButton.isEnabled = true
        // With no live Checkout+ beside it (hidden, or disabled and not loading) Checkout becomes the lead action.
        let secondaryLeads = !resolved.primaryVisible || (!resolved.primaryEnabled && !resolved.primaryLoading)
        secondaryButton.backgroundColor = secondaryLeads ? colors.primaryButtonBackground : colors.secondaryButtonBackground
        secondaryButton.layer.cornerRadius = theme.buttonCornerRadius
        secondaryButton.layer.borderColor = (secondaryLeads ? colors.primaryButtonBackground : colors.secondaryButtonBorder).cgColor
        secondaryTitleLabel.text = resolved.secondaryTitle
        secondaryTitleLabel.font = fonts.buttonTitle
        secondaryTitleLabel.textColor = secondaryLeads ? colors.primaryButtonText : colors.secondaryButtonText

        renderAccessibility(subtitle: subtitle)
    }

    private func renderAccessibility(subtitle: String) {
        primaryButton.isAccessibilityElement = true
        primaryButton.accessibilityLabel = subtitle.isEmpty ? resolved.primaryTitle : resolved.primaryTitle + ", " + subtitle
        primaryButton.accessibilityValue = resolved.primaryLoading ? "Loading" : nil
        var traits: UIAccessibilityTraits = .button
        if !resolved.primaryEnabled { traits.insert(.notEnabled) }
        if state.optedIn { traits.insert(.selected) }
        primaryButton.accessibilityTraits = traits

        secondaryButton.isAccessibilityElement = true
        secondaryButton.accessibilityLabel = resolved.secondaryTitle
        secondaryButton.accessibilityTraits = .button
    }

    // sendActions(for:) reaches a disabled UIButton's targets in tests, so the guard lives here, not on isEnabled alone.
    @objc private func primaryTapped() {
        guard resolved.primaryVisible, resolved.primaryEnabled else { return }
        onCheckoutPlus?()
    }

    @objc private func secondaryTapped() {
        onCheckout?()
    }
}

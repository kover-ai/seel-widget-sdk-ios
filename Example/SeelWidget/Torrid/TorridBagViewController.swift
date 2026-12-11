import UIKit
import SeelWidget

// Feeds the card from the holder because quotes only arrive over the network through the public API;
// a real host would call SeelWFPView.setup instead and drive the holder from its result.
final class TorridStateFeed: WFPWidgetLayoutProvider {
    var defaultShowDisclaimer: Bool { inner.defaultShowDisclaimer }
    private let inner: WFPWidgetLayoutProvider
    private let state: TorridBagState

    init(_ inner: WFPWidgetLayoutProvider, state: TorridBagState) {
        self.inner = inner
        self.state = state
    }

    func buildLayout(in container: UIView, actions: WFPWidgetLayoutActions) {
        inner.buildLayout(in: container, actions: WFPWidgetLayoutActions(
            onInfoTapped: actions.onInfoTapped,
            onToggleChanged: { [state] isOn in state.setOptedIn(isOn) },
            onDisabledTapped: actions.onDisabledTapped))
    }

    func updateLayout(in container: UIView, data: WFPWidgetLayoutData) {
        inner.updateLayout(in: container, data: WFPWidgetLayoutData(
            quoteResponse: state.quote, loading: state.isLoading, toggleStyle: data.toggleStyle,
            toggleIsOn: state.optedIn, normalBackgroundColor: data.normalBackgroundColor,
            selectedBackgroundColor: data.selectedBackgroundColor,
            disabledBackgroundColor: data.disabledBackgroundColor, showDisclaimer: data.showDisclaimer))
    }
}

final class TorridSummaryStack: UIStackView {

    var rows: [TorridSummaryRow] = [] {
        didSet {
            arrangedSubviews.forEach { $0.removeFromSuperview() }
            for (index, row) in rows.enumerated() {
                let isTotal = index == rows.count - 1
                let font = UIFont.systemFont(ofSize: 14, weight: isTotal ? .bold : .regular)
                let title = UILabel(), amount = UILabel()
                title.text = row.title
                amount.text = row.amount
                [title, amount].forEach { $0.font = font }
                amount.textAlignment = .right
                amount.accessibilityIdentifier = "torrid.summary.\(index)"
                let line = UIStackView(arrangedSubviews: [title, amount])
                line.distribution = .equalSpacing
                addArrangedSubview(line)
            }
        }
    }

    init() {
        super.init(frame: .zero)
        axis = .vertical
        spacing = 6
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

enum TorridScreenLayout {

    static func pin(_ content: UIView, in controller: UIViewController) {
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        content.translatesAutoresizingMaskIntoConstraints = false
        controller.view.backgroundColor = .white
        controller.view.addSubview(scroll)
        scroll.addSubview(content)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: controller.view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: controller.view.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: controller.view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: controller.view.trailingAnchor),
            content.topAnchor.constraint(equalTo: scroll.topAnchor, constant: 16),
            content.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -16),
            content.leadingAnchor.constraint(equalTo: controller.view.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: controller.view.trailingAnchor, constant: -16),
        ])
    }

    static func stack(_ views: [UIView]) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .vertical
        stack.spacing = 16
        return stack
    }

    static func card(_ provider: WFPWidgetLayoutProvider) -> SeelWFPView {
        let view = SeelWFPView(frame: .zero)
        view.backgroundColor = .clear
        view.customLayoutProvider = provider
        return view
    }
}

public final class TorridBagViewController: UIViewController {

    public let state: TorridBagState
    public var navigate: (TorridBagState) -> Void = { _ in }

    private let theme: SeelTheme
    private let summary = TorridSummaryStack()
    private let checkoutPlus = SeelCheckoutPlusView()
    private let cartCard: SeelWFPView
    private let picker = UISegmentedControl(items: TorridScenario.allCases.map { $0.title })

    public init(state: TorridBagState = TorridBagState()) {
        let theme = TorridTheme.make()
        self.state = state
        self.theme = theme
        cartCard = TorridScreenLayout.card(TorridStateFeed(TorridCartCardLayout(theme: theme), state: state))
        super.init(nibName: nil, bundle: nil)
        title = "Bag"
        navigate = { [weak self] state in
            self?.navigationController?.pushViewController(TorridCheckoutViewController(state: state), animated: true)
        }
    }

    public required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        picker.selectedSegmentIndex = TorridScenario.shipOnly.rawValue
        picker.addTarget(self, action: #selector(scenarioChanged), for: .valueChanged)
        checkoutPlus.accessibilityIdentifier = "torrid.bag.checkoutPlus"
        checkoutPlus.theme = theme
        checkoutPlus.onCheckoutPlus = { [weak self] in self?.choose(optIn: true) }
        checkoutPlus.onCheckout = { [weak self] in self?.choose(optIn: false) }
        TorridScreenLayout.pin(TorridScreenLayout.stack([picker, summary, cartCard, checkoutPlus]), in: self)
        render()
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        state.onChange = { [weak self] in self?.render() }
        render()
    }

    private func choose(optIn: Bool) {
        state.setOptedIn(optIn)
        navigate(state)
    }

    @objc private func scenarioChanged() {
        if let scenario = TorridScenario(rawValue: picker.selectedSegmentIndex) { state.apply(scenario) }
    }

    private func render() {
        guard isViewLoaded else { return }
        summary.rows = state.summaryRows
        checkoutPlus.state = state.checkoutPlusState
        cartCard.setToggleState(state.optedIn)
    }
}

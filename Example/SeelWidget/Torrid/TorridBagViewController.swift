import UIKit
import SeelWidget

public final class TorridBagViewController: UIViewController {

    public let state: TorridBagState
    public var navigate: (TorridBagState) -> Void = { _ in }

    private let theme: SeelTheme
    private let summary = TorridSummaryStack()
    private let checkoutPlus = SeelCheckoutPlusView()
    private let cartLayout: TorridCartCardLayout
    private let cartCard: SeelWFPView
    private let picker = UISegmentedControl(items: TorridScenario.allCases.map { $0.title })

    private let loadsQuote: Bool
    private var hasAppeared = false

    public init(state: TorridBagState = TorridBagState(), loadsQuote: Bool = true) {
        let theme = TorridTheme.make()
        self.state = state
        self.theme = theme
        self.loadsQuote = loadsQuote
        cartLayout = TorridCartCardLayout(theme: theme)
        cartCard = TorridScreenLayout.card(cartLayout)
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
        if loadsQuote { TorridQuoteLoader.load(cartCard, state: state, refresh: false) }
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        state.onChange = { [weak self] in self?.render() }
        TorridQuoteLoader.bind(cartCard, to: state)
        // Checkout may have fetched a different quote into the holder; the SDK card's own quote, which its Learn more
        // screen shows, is brought back in line.
        if hasAppeared, loadsQuote { TorridQuoteLoader.load(cartCard, state: state, refresh: true) }
        hasAppeared = true
        render()
    }

    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // A covered screen's card can still get a late quote response, which must not overwrite a choice made on top.
        TorridQuoteLoader.unbind(cartCard)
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
        // The SDK card draws its own last quote; the holder's is the one the summary and Checkout+ use.
        cartLayout.updateLayout(in: cartCard, data: WFPWidgetLayoutData(
            quoteResponse: state.isLoading ? nil : state.quote, loading: state.isLoading, toggleStyle: SeelWFPView.toggleStyle,
            toggleIsOn: state.optedIn, normalBackgroundColor: .clear, selectedBackgroundColor: .clear,
            disabledBackgroundColor: .clear, showDisclaimer: cartLayout.defaultShowDisclaimer))
    }
}

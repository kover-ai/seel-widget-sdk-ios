import UIKit
import SeelWidget

public final class TorridCheckoutViewController: UIViewController {

    public let state: TorridBagState

    private let summary = TorridSummaryStack()
    private let checkboxLayout: TorridCheckoutCardLayout
    private let checkboxCard: SeelWFPView
    private let reviewLayout: TorridCheckoutCardLayout
    // A plain view drawn from the holder, so the screen sends one request; while it is in flight this card shows the
    // loading placeholder, because the holder's quote is still the previous screen's.
    private let reviewCard = UIView()
    private let reviewHeading = UILabel()

    private let loadsQuote: Bool

    public init(state: TorridBagState, loadsQuote: Bool = true) {
        self.state = state
        self.loadsQuote = loadsQuote
        let theme = TorridTheme.make()
        checkboxLayout = TorridCheckoutCardLayout(mode: .checkbox, theme: theme)
        checkboxCard = TorridScreenLayout.card(checkboxLayout)
        reviewLayout = TorridCheckoutCardLayout(mode: .readOnly, theme: theme)
        super.init(nibName: nil, bundle: nil)
        title = "Checkout"
    }

    public required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        reviewHeading.text = "Review"
        reviewHeading.font = .systemFont(ofSize: 16, weight: .bold)
        reviewHeading.textColor = TorridTheme.make().colors.textPrimary
        reviewCard.accessibilityIdentifier = "torrid.checkout.review"
        // The info screen belongs to the SDK card, so the review card's Learn more opens it there.
        reviewLayout.buildLayout(in: reviewCard, actions: WFPWidgetLayoutActions(
            onInfoTapped: { [weak self] in self?.checkboxLayout.showInfo() },
            onToggleChanged: { _ in },
            onDisabledTapped: {}))
        TorridScreenLayout.pin(TorridScreenLayout.stack([checkboxCard, summary, reviewHeading, reviewCard]), in: self)
        render()
        if loadsQuote { TorridQuoteLoader.load(checkboxCard, state: state, refresh: true) }
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        state.onChange = { [weak self] in self?.render() }
        TorridQuoteLoader.bind(checkboxCard, to: state)
        render()
    }

    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // A covered screen's card can still get a late quote response, which must not overwrite a choice made on top.
        TorridQuoteLoader.unbind(checkboxCard)
    }

    private func render() {
        guard isViewLoaded else { return }
        summary.rows = state.summaryRows
        checkboxCard.setToggleState(state.optedIn)
        reviewLayout.updateLayout(in: reviewCard, data: WFPWidgetLayoutData(
            quoteResponse: state.isLoading ? nil : state.quote, loading: state.isLoading, toggleStyle: SeelWFPView.toggleStyle,
            toggleIsOn: state.optedIn, normalBackgroundColor: .clear, selectedBackgroundColor: .clear,
            disabledBackgroundColor: .clear, showDisclaimer: reviewLayout.defaultShowDisclaimer))
        // The review card repeats the offer, so it only appears once the shopper has opted in.
        reviewCard.isHidden = reviewCard.isHidden || !state.optedIn
        reviewHeading.isHidden = reviewCard.isHidden
    }
}

import UIKit
import SeelWidget

public final class TorridCheckoutViewController: UIViewController {

    public let state: TorridBagState

    private let summary = TorridSummaryStack()
    private let checkboxCard: SeelWFPView
    private let reviewCard: SeelWFPView

    private let loadsQuote: Bool

    public init(state: TorridBagState, loadsQuote: Bool = true) {
        self.state = state
        self.loadsQuote = loadsQuote
        let theme = TorridTheme.make()
        checkboxCard = TorridScreenLayout.card(TorridCheckoutCardLayout(mode: .checkbox, theme: theme))
        reviewCard = TorridScreenLayout.card(TorridCheckoutCardLayout(mode: .readOnly, theme: theme))
        super.init(nibName: nil, bundle: nil)
        title = "Checkout"
    }

    public required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        let review = UILabel()
        review.text = "Review"
        review.font = .systemFont(ofSize: 16, weight: .bold)
        TorridScreenLayout.pin(TorridScreenLayout.stack([summary, checkboxCard, review, reviewCard]), in: self)
        [checkboxCard, reviewCard].forEach { TorridQuoteLoader.bind($0, to: state) }
        render()
        if loadsQuote { [checkboxCard, reviewCard].forEach { TorridQuoteLoader.load($0, state: state, refresh: true) } }
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        state.onChange = { [weak self] in self?.render() }
        render()
    }

    private func render() {
        guard isViewLoaded else { return }
        summary.rows = state.summaryRows
        checkboxCard.setToggleState(state.optedIn)
        reviewCard.setToggleState(state.optedIn)
    }
}

import UIKit
import SeelWidget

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
                // The screen background is fixed white, so a dynamic label colour would turn white in dark mode.
                [title, amount].forEach {
                    $0.font = font
                    $0.textColor = TorridTheme.make().colors.textPrimary
                }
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
            content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -16),
            content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -16),
            // Without a width tied to the frame the content size is ambiguous and the screen scrolls sideways.
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -32),
        ])
    }

    static func stack(_ views: [UIView]) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .vertical
        stack.spacing = 16
        return stack
    }

    @MainActor
    static func card(_ provider: WFPWidgetLayoutProvider) -> SeelWFPView {
        let view = SeelWFPView(frame: .zero)
        view.backgroundColor = .clear
        view.customLayoutProvider = provider
        view.customInfoLayoutProvider = TorridInfoLayout()
        return view
    }
}

enum TorridQuoteLoader {

    nonisolated(unsafe) private static var pendingRequestKey: UInt8 = 0

    static func bind(_ card: SeelWFPView, to state: TorridBagState) {
        card.optedIn = { [weak card, weak state] opted, quote in
            guard let state = state else { return }
            // While a request is pending the SDK forces false for a tap or an info-screen choice; the response syncs the holder.
            if !state.isLoading {
                state.setQuote(quote)
                // A quote error or a rejected quote also reports false, which is not the shopper's choice.
                if let quote = quote, TorridBagState.isUsable(quote) { state.setOptedIn(opted) }
            }
            card?.setToggleState(state.optedIn)
            // The info screen's opt-in sets the SDK toggle after this callback returns, so a refused one is re-asserted after it.
            if state.optedIn != opted {
                DispatchQueue.main.async { [weak card, weak state] in
                    guard let state = state else { return }
                    card?.setToggleState(state.optedIn)
                }
            }
        }
    }

    // The view starts with its toggle on, so it is aligned with the holder first or the first quote would opt in.
    static func load(_ card: SeelWFPView, state: TorridBagState, refresh: Bool) {
        guard let request = try? TorridFixtures.request(subtotal: state.subtotal) else {
            // A request that cannot be built must show as a failed quote, not a card stuck empty.
            state.setQuote(nil)
            return
        }
        card.setToggleState(state.optedIn)
        let id = state.beginRequest()
        // SeelWFPView drops the response of a view that is gone, so the request ends with its card instead.
        objc_setAssociatedObject(card, &pendingRequestKey, PendingRequest(state: state, id: id), .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        let done: (Result<QuotesResponse, NetworkError>) -> Void = { [weak state] result in
            finish(result, request: id, state: state)
        }
        if refresh {
            card.updateWidgetWhenChanged(request, completion: done)
        } else {
            card.setup(request, completion: done)
        }
    }

    // Covered is not gone: a cancelled back swipe re-appears the screen and its response must still land, so only
    // the card's deallocation cancels its request.
    static func unbind(_ card: SeelWFPView) {
        card.optedIn = nil
    }

    static func finish(_ result: Result<QuotesResponse, NetworkError>, request id: Int, state: TorridBagState?) {
        // The SDK reports a superseded request as cancelled; the newer request's result is the one that fills the holder.
        if case .failure(.cancelled) = result { return }
        state?.finishRequest(id, quote: try? result.get())
    }

    private final class PendingRequest {
        private weak var state: TorridBagState?
        private let id: Int

        init(state: TorridBagState, id: Int) {
            self.state = state
            self.id = id
        }

        deinit { state?.cancelRequest(id) }
    }
}

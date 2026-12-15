import UIKit

/// Data passed to widget layout providers for rendering (experimental public API).
public struct WFPWidgetLayoutData {
    public let quoteResponse: QuotesResponse?
    public let loading: Bool
    public let toggleStyle: ToggleStyle
    public let toggleIsOn: Bool
    public let normalBackgroundColor: UIColor
    public let selectedBackgroundColor: UIColor
    public let disabledBackgroundColor: UIColor
    public let showDisclaimer: Bool

    public init(
        quoteResponse: QuotesResponse?,
        loading: Bool,
        toggleStyle: ToggleStyle,
        toggleIsOn: Bool,
        normalBackgroundColor: UIColor,
        selectedBackgroundColor: UIColor,
        disabledBackgroundColor: UIColor,
        showDisclaimer: Bool
    ) {
        self.quoteResponse = quoteResponse
        self.loading = loading
        self.toggleStyle = toggleStyle
        self.toggleIsOn = toggleIsOn
        self.normalBackgroundColor = normalBackgroundColor
        self.selectedBackgroundColor = selectedBackgroundColor
        self.disabledBackgroundColor = disabledBackgroundColor
        self.showDisclaimer = showDisclaimer
    }
}

/// Callbacks a widget layout triggers back to SeelWFPView (experimental public API).
public struct WFPWidgetLayoutActions {
    public let onInfoTapped: () -> Void
    public let onToggleChanged: (_ isOn: Bool) -> Void
    public let onDisabledTapped: () -> Void

    public init(
        onInfoTapped: @escaping () -> Void,
        onToggleChanged: @escaping (_ isOn: Bool) -> Void,
        onDisabledTapped: @escaping () -> Void
    ) {
        self.onInfoTapped = onInfoTapped
        self.onToggleChanged = onToggleChanged
        self.onDisabledTapped = onDisabledTapped
    }
}

/// Defines how the WFP widget builds its UI (experimental public API; may change).
/// Class-bound so SeelWFPView can compare providers by identity.
@MainActor
public protocol WFPWidgetLayoutProvider: AnyObject {

    /// Default value for showDisclaimer when the host has not explicitly set it.
    var defaultShowDisclaimer: Bool { get }

    /// Called once to create and add subviews into the container.
    func buildLayout(
        in container: UIView,
        actions: WFPWidgetLayoutActions
    )

    /// Called whenever data changes (quote loaded, toggle state, loading, etc.).
    func updateLayout(
        in container: UIView,
        data: WFPWidgetLayoutData
    )
}

/// Factory that returns the correct widget layout provider based on brandType.
@MainActor
enum WFPWidgetLayoutFactory {
    static func provider(for brandType: String?) -> WFPWidgetLayoutProvider {
        switch brandType {
        case "ebth-wfp":
            return EBTHWFPWidgetLayout()
        default:
            return DefaultWFPWidgetLayout()
        }
    }
}

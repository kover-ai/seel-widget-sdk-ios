import UIKit
import ObjectiveC

/// Defines how the WFP info modal builds its UI (experimental public API; may change).
@MainActor
public protocol WFPInfoLayoutProvider {
    var preferredPresentationStyle: UIModalPresentationStyle { get }

    func buildLayout(
        in viewController: UIViewController,
        quoteResponse: QuotesResponse?,
        actions: WFPInfoLayoutActions
    )
}

public extension WFPInfoLayoutProvider {
    var preferredPresentationStyle: UIModalPresentationStyle { .overFullScreen }
}

/// Callbacks an info layout triggers back to the SDK (experimental public API).
public struct WFPInfoLayoutActions {
    public let onClose: () -> Void
    public let onOptIn: () -> Void
    public let onNoNeed: () -> Void
    public let onPrivacyPolicy: () -> Void
    public let onTerms: () -> Void

    public init(
        onClose: @escaping () -> Void,
        onOptIn: @escaping () -> Void,
        onNoNeed: @escaping () -> Void,
        onPrivacyPolicy: @escaping () -> Void,
        onTerms: @escaping () -> Void
    ) {
        self.onClose = onClose
        self.onOptIn = onOptIn
        self.onNoNeed = onNoNeed
        self.onPrivacyPolicy = onPrivacyPolicy
        self.onTerms = onTerms
    }
}

/// Bridges a closure to UIButton's target-action pattern (iOS 12+ compatible).
final class ClosureTarget: NSObject {
    private let handler: () -> Void
    
    init(_ handler: @escaping () -> Void) {
        self.handler = handler
    }
    
    @objc func invoke() {
        handler()
    }
}

private var closureTargetsKey: UInt8 = 0

extension UIButton {
    /// Adds a closure-based tap handler compatible with iOS 12+.
    /// Retains the target via associated objects so it stays alive with the button.
    func addTapHandler(_ handler: @escaping () -> Void) {
        let target = ClosureTarget(handler)
        addTarget(target, action: #selector(ClosureTarget.invoke), for: .touchUpInside)
        
        var targets = objc_getAssociatedObject(self, &closureTargetsKey) as? [ClosureTarget] ?? []
        targets.append(target)
        objc_setAssociatedObject(self, &closureTargetsKey, targets, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
}

/// Factory that returns the correct layout provider based on brandType.
/// Add new cases here as more brand types are supported.
@MainActor
enum WFPInfoLayoutFactory {
    static func provider(for brandType: String?) -> WFPInfoLayoutProvider {
        switch brandType {
        case "ebth-wfp":
            return EBTHWFPInfoLayout()
        default:
            return DefaultWFPInfoLayout()
        }
    }
}

import UIKit

extension UIControl {
    // SwiftPM tests run without a host app, so sendActions(for:) has no UIApplication to route through.
    func simulateTap() {
        for case let target as NSObject in allTargets {
            for name in actions(forTarget: target, forControlEvent: .touchUpInside) ?? [] {
                _ = target.perform(Selector(name), with: self)
            }
        }
    }
}

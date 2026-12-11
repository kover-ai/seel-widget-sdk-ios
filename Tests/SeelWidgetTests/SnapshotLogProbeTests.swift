import XCTest
import UIKit

@MainActor
final class SnapshotLogProbeTests: XCTestCase {
    func testProbeEmitsARedSnapshotLine() {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 40, height: 20))
        view.backgroundColor = .red
        SnapshotLog.emit(name: "probe", view: view)
    }
}

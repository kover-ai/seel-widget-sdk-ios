import XCTest
import UIKit

enum TemplateSnapshotLog {
    @MainActor
    static func emit(name: String, view: UIView) {
        view.setNeedsLayout()
        view.layoutIfNeeded()
        let size = view.bounds.size
        XCTAssertGreaterThan(size.width, 0, name)
        XCTAssertGreaterThan(size.height, 0, name)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        // layer.render works for views that are not in a window; drawHierarchy would return blank.
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            view.layer.render(in: context.cgContext)
        }
        guard let png = image.pngData() else {
            XCTFail("no png for \(name)")
            return
        }
        print("SEEL_SNAPSHOT \(name) \(png.base64EncodedString())")
    }
}

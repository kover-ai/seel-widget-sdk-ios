import XCTest

final class TorridExampleProjectTests: XCTestCase {

    private let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func testEveryTorridSourceIsWiredIntoTheExampleApp() throws {
        let torridDir = root.appendingPathComponent("Example/SeelWidget/Torrid")
        let files = try FileManager.default.contentsOfDirectory(atPath: torridDir.path)
            .filter { $0.hasSuffix(".swift") }
        XCTAssertFalse(files.isEmpty)

        let project = try String(contentsOf: root.appendingPathComponent("Example/SeelWidget.xcodeproj/project.pbxproj"))
        let lines = project.components(separatedBy: "\n")
        for file in files {
            XCTAssertTrue(
                lines.contains { $0.contains("isa = PBXFileReference") && $0.contains("path = \(file);") },
                "\(file) has no PBXFileReference")
            XCTAssertTrue(
                lines.contains { $0.contains("isa = PBXBuildFile") && $0.contains("/* \(file) in Sources */") },
                "\(file) has no PBXBuildFile")
        }
    }
}

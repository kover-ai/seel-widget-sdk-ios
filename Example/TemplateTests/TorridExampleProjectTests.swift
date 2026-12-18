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
        let phase = try XCTUnwrap(
            project.range(of: "607FACCC1AFB9204008FA782 /* Sources */ = {").flatMap { start in
                project.range(of: "};", range: start.upperBound..<project.endIndex).map { project[start.upperBound..<$0.lowerBound] }
            }, "SeelWidget_Example Sources phase not found")
        for file in files {
            XCTAssertTrue(
                lines.contains { $0.contains("isa = PBXFileReference") && $0.contains("path = \(file);") },
                "\(file) has no PBXFileReference")
            let buildLine = lines.first { $0.contains("isa = PBXBuildFile") && $0.contains("/* \(file) in Sources */") }
            XCTAssertNotNil(buildLine, "\(file) has no PBXBuildFile")
            let id = buildLine?.trimmingCharacters(in: .whitespaces).components(separatedBy: " ").first ?? ""
            XCTAssertTrue(phase.contains("\(id) /* \(file) in Sources */"), "\(file) is not in the SeelWidget_Example Sources phase")
        }
    }
}

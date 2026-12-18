// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "SeelWidget",
    platforms: [
        .iOS(.v13)
    ],
    products: [
        .library(
            name: "SeelWidget",
            targets: ["SeelWidget"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/SnapKit/SnapKit.git", from: "5.6.0")
    ],
    targets: [
        .target(
            name: "SeelWidget",
            dependencies: ["SnapKit"],
            path: "SeelWidget",
            resources: [
                .process("Assets"),
                .copy("PrivacyInfo.xcprivacy")
            ]
        ),
        .target(
            name: "ExampleTemplate",
            dependencies: ["SeelWidget"],
            path: "Example/SeelWidget/Torrid",
            exclude: ["README.md"]
        ),
        .testTarget(
            name: "SeelWidgetTests",
            dependencies: ["SeelWidget"],
            path: "Tests/SeelWidgetTests"
        ),
        .testTarget(
            name: "SeelWidgetPublicAPITests",
            dependencies: ["SeelWidget"],
            path: "Tests/SeelWidgetPublicAPITests"
        ),
        .testTarget(
            name: "ExampleTemplateTests",
            dependencies: ["ExampleTemplate", "SeelWidget"],
            path: "Example/TemplateTests"
        ),
    ]
)

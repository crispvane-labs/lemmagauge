// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "LemmaGaugeCore",
    platforms: [
        .macOS(.v15),
        .iOS(.v18),
    ],
    products: [
        .library(
            name: "LemmaGaugeCore",
            targets: ["LemmaGaugeCore"]
        ),
    ],
    targets: [
        .target(
            name: "LemmaGaugeCore",
            swiftSettings: [
                .enableUpcomingFeature("ExistentialAny"),
            ]
        ),
        .testTarget(
            name: "LemmaGaugeCoreTests",
            dependencies: ["LemmaGaugeCore"]
        ),
    ]
)

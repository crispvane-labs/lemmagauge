// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "LemmaGauge",
    platforms: [
        .macOS(.v15),
        .iOS(.v18),
    ],
    products: [
        .library(
            name: "LemmaGaugeCore",
            targets: ["LemmaGaugeCore"]
        ),
        .executable(
            name: "LemmaGaugeApp",
            targets: ["LemmaGaugeApp"]
        ),
    ],
    targets: [
        .target(
            name: "LemmaGaugeCore",
            swiftSettings: [
                .enableUpcomingFeature("ExistentialAny"),
            ]
        ),
        .executableTarget(
            name: "LemmaGaugeApp",
            dependencies: ["LemmaGaugeCore"],
            resources: [
                .copy("PrivacyInfo.xcprivacy"),
            ],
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

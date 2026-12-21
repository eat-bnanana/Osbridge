// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Osbridge",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Osbridge", targets: ["Osbridge"])
    ],
    targets: [
        .executableTarget(
            name: "Osbridge",
            path: "Sources/Osbridge",
            resources: [
                .process("Resources")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "OsbridgeTests",
            dependencies: ["Osbridge"],
            path: "Tests/OsbridgeTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)

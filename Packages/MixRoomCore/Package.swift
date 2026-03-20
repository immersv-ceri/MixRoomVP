// swift-tools-version: 6.0
// MixRoomCore – shared logic for MixRoomVP

import PackageDescription

let package = Package(
    name: "MixRoomCore",
    platforms: [
        .visionOS(.v2)
    ],
    products: [
        .library(name: "MixRoomCore", targets: ["MixRoomCore"])
    ],
    targets: [
        .target(
            name: "MixRoomCore",
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "MixRoomCoreTests",
            dependencies: ["MixRoomCore"]
        )
    ]
)

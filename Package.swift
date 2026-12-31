// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "Touchbara",
    // macOS 27 is the floor; .v27 needs swift-tools-version 6.4.
    // build_app.sh writes the same value as LSMinimumSystemVersion.
    platforms: [
        .macOS(.v27)
    ],
    products: [
        .library(name: "TouchbaraCore", targets: ["TouchbaraCore"]),
        .executable(name: "Touchbara", targets: ["Touchbara"])
    ],
    // Sparkle is pinned exactly. Only the Touchbara executable depends on it; the core targets never import it.
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.1")
    ],
    targets: [
        .target(
            name: "TouchbaraCore",
            path: "Sources/TouchbaraCore"
        ),
        // Swift 5 language mode: AppKit delegates and C callback blocks. Core stays in Swift 6 mode.
        .target(
            name: "TouchbaraSystem",
            dependencies: ["TouchbaraCore"],
            path: "Sources/TouchbaraSystem",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "Touchbara",
            dependencies: [
                "TouchbaraCore",
                "TouchbaraSystem",
                .product(name: "Sparkle", package: "Sparkle")
            ],
            path: "Sources/Touchbara",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "TouchbaraCoreTests",
            dependencies: ["TouchbaraCore"],
            path: "Tests/TouchbaraCoreTests"
        ),
        .testTarget(
            name: "TouchbaraSystemTests",
            dependencies: ["TouchbaraSystem", "TouchbaraCore"],
            path: "Tests/TouchbaraSystemTests"
        )
    ]
)

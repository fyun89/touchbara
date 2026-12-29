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
            dependencies: ["TouchbaraCore", "TouchbaraSystem"],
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

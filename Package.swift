// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Resolve",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Resolve", targets: ["Resolve"])
    ],
    targets: [
        .executableTarget(
            name: "Resolve",
            path: "Sources/Resolve"
        ),
        .testTarget(
            name: "ResolveTests",
            dependencies: ["Resolve"],
            path: "Tests/ResolveTests"
        )
    ]
)

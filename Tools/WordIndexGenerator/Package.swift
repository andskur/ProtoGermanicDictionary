// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WordIndexGenerator",
    platforms: [
        .macOS(.v14),
    ],
    dependencies: [
        .package(url: "https://github.com/andskur/wurda-swift.git", exact: "0.6.0"),
    ],
    targets: [
        .executableTarget(
            name: "WordIndexGenerator",
            dependencies: [
                .product(name: "Wurda", package: "wurda-swift"),
            ]
        ),
    ]
)

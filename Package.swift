// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "HamPaste",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "HamPaste", targets: ["HamPaste"])
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "6.29.0"),
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts.git", exact: "1.0.0"),
    ],
    targets: [
        .executableTarget(
            name: "HamPaste",
            dependencies: [
                .product(name: "GRDB", package: "GRDB.swift"),
                "KeyboardShortcuts",
            ],
            path: "Sources/HamPaste",
            resources: [.copy("Mascot")]
        ),
        .testTarget(
            name: "HamPasteTests",
            dependencies: [
                "HamPaste",
                .product(name: "GRDB", package: "GRDB.swift"),
            ],
            path: "Tests/HamPasteTests"
        ),
    ]
)

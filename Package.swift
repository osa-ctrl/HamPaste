// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "FastPaste",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "FastPaste", targets: ["FastPaste"])
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "6.29.0"),
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts.git", exact: "1.0.0"),
    ],
    targets: [
        .executableTarget(
            name: "FastPaste",
            dependencies: [
                .product(name: "GRDB", package: "GRDB.swift"),
                "KeyboardShortcuts",
            ],
            path: "Sources/FastPaste"
        ),
        .testTarget(
            name: "FastPasteTests",
            dependencies: [
                "FastPaste",
                .product(name: "GRDB", package: "GRDB.swift"),
            ],
            path: "Tests/FastPasteTests"
        ),
    ]
)

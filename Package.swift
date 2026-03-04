// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "countdown-sdk-ios",
    platforms: [.iOS(.v16), .macOS(.v13), .watchOS(.v9)],
    products: [
        .library(name: "CountdownSDK", targets: ["CountdownSDK"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift", from: "7.0.0"),
    ],
    targets: [
        .target(
            name: "CountdownSDK",
            dependencies: [.product(name: "GRDB", package: "GRDB.swift")],
            path: "Sources/CountdownSDK"
        ),
    ]
)

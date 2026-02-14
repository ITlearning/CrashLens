// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CrashLens",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "crashlens", targets: ["CrashLensCLI"]),
        .library(name: "CrashLensCore", targets: ["CrashLensCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.5.0"),
    ],
    targets: [
        .target(
            name: "CrashLensCore"
        ),
        .executableTarget(
            name: "CrashLensCLI",
            dependencies: [
                "CrashLensCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]
        ),
        .testTarget(
            name: "CrashLensCoreTests",
            dependencies: ["CrashLensCore"]
        ),
    ]
)

// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "LoikMonKit",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "MonCore", targets: ["MonCore"]),
        .library(name: "MonEngine", targets: ["MonEngine"]),
        .executable(name: "loikmon-read", targets: ["loikmon-read"]),
    ],
    dependencies: [
        // Exact versions: a different version can change what the model reads. Check the accuracy after an update.
        .package(url: "https://github.com/ml-explore/mlx-swift-lm", exact: "3.33.0", traits: []),
        .package(url: "https://github.com/ml-explore/mlx-swift", .upToNextMinor(from: "0.33.1")),
    ],
    targets: [
        // Spelling rules, documents and export. Foundation only, so that it can be tested without a Mac.
        .target(name: "MonCore", resources: [.process("Resources")]),
        // The model that reads the pictures.
        .target(
            name: "MonEngine",
            dependencies: [
                "MonCore",
                .product(name: "MLX", package: "mlx-swift"),
                .product(name: "MLXNN", package: "mlx-swift"),
                .product(name: "MLXVLM", package: "mlx-swift-lm"),
                .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
            ]
        ),
        // Reads one picture from the command line, to compare the app with the Python version.
        .executableTarget(name: "loikmon-read", dependencies: ["MonCore", "MonEngine"]),
        .testTarget(name: "MonCoreTests", dependencies: ["MonCore"], resources: [.copy("Fixtures")]),
        .testTarget(name: "MonEngineTests", dependencies: ["MonEngine"]),
    ],
    swiftLanguageModes: [.v6]
)

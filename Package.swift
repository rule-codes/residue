// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "residue",
    platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)],
    products: [
        .library(name: "Residue", targets: ["Residue"])
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/cpu", branch: "main"),
        .package(url: "https://github.com/rule-codes/integer", branch: "main"),
        .package(url: "https://github.com/rule-codes/random", branch: "main"),
    ],
    targets: [
        .target(
            name: "Residue",
            dependencies: [
                .product(name: "CPU", package: "cpu")
            ],
            path: "Sources/Residue"
        ),
        .testTarget(
            name: "Residue Tests",
            dependencies: [
                .target(name: "Residue"),
                .product(name: "Byte", package: "byte"),
                .product(name: "CPU", package: "cpu"),
                .product(name: "Integer", package: "integer"),
                .product(name: "Random", package: "random"),
            ],
            path: "Tests/Residue Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}

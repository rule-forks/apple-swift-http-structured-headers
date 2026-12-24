// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "apple-swift-http-structured-headers",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "StructuredFieldValues", targets: ["StructuredFieldValues"]),
        .library(name: "RawStructuredFieldValues", targets: ["RawStructuredFieldValues"]),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/ietf-rfc-9651", branch: "main")
    ],
    targets: [
        .target(
            name: "RawStructuredFieldValues",
            dependencies: [
                .product(name: "IETF RFC 9651", package: "ietf-rfc-9651")
            ]
        ),
        .target(
            name: "StructuredFieldValues",
            dependencies: [
                .target(name: "RawStructuredFieldValues")
            ]
        ),
        .executableTarget(
            name: "sh-parser",
            dependencies: [
                .target(name: "RawStructuredFieldValues")
            ]
        ),
        .testTarget(
            name: "StructuredFieldValuesTests",
            dependencies: [
                .target(name: "RawStructuredFieldValues"),
                .target(name: "StructuredFieldValues"),
            ]
        ),
        .testTarget(
            name: "StructuredFieldValues Fork Tests",
            dependencies: [
                .target(name: "RawStructuredFieldValues"),
                .target(name: "StructuredFieldValues"),
            ],
            path: "Fork Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro, .test].contains(target.type) {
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

for target in package.targets where target.type == .test {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("ImmutableWeakCaptures"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
        ]
}

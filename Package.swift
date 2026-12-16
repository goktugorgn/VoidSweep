// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "VoidSweep",
    defaultLocalization: "tr",
    platforms: [.macOS("27.0")],
    products: [
        .executable(name: "VoidSweep", targets: ["VoidSweep"])
    ],
    targets: [
        .target(name: "VoidSweepCore"),
        .executableTarget(name: "VoidSweep", dependencies: ["VoidSweepCore"]),
        .testTarget(
            name: "VoidSweepCoreTests", dependencies: ["VoidSweepCore", "VoidSweep"],
            resources: [
                .copy("Fixtures/Grays.mp4"), .copy("Fixtures/Grays.webp"), .copy("Fixtures/Still.webp")
            ]
        )
    ]
)
